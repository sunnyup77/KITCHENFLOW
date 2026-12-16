import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/errors/app_failure.dart';
import 'package:kitchenflow/core/network/api_client.dart';
import 'package:kitchenflow/core/network/api_client_provider.dart';
import 'package:kitchenflow/core/network/foodsetu_endpoint.dart';
import 'package:kitchenflow/core/network/hosted_auth.dart';
import 'package:kitchenflow/core/session/connectivity_state.dart';
import 'package:kitchenflow/core/session/network_link_provider.dart';
import 'package:kitchenflow/core/session/session_controller.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/core/session/session_store.dart';
import 'package:kitchenflow/features/menu/menu_controller.dart';
import 'package:kitchenflow/features/menu/menu_item.dart';
import 'package:kitchenflow/features/menu/menu_repository.dart';

import '../core/fake_session_store.dart';
import '../core/fake_transport.dart';
import 'menu_fixture.dart';

const draft = MenuDraft(name: '  Review addition  ', pricePaise: 0);

void main() {
  Future<void> verify(
    ProviderContainer container, {
    StaffRole role = StaffRole.orderTaker,
  }) async {
    final auth = container.read(productionSessionProvider.notifier);
    await auth.acceptVerified(
      verificationGeneration: auth.beginVerification(),
      accountId: 1,
      role: role,
      credential: SessionCredential(
        token: 'a' * 64,
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
  }

  Future<ProviderContainer> setup(
    FakeTransport transport, {
    Stream<NetworkLink>? links,
    StaffRole role = StaffRole.orderTaker,
    Set<FoodSetuOperation>? allowed,
  }) async {
    final container = ProviderContainer.test(
      overrides: [
        sessionStoreProvider.overrideWithValue(TestStore()),
        networkLinkProvider.overrideWith(
          (_) => links ?? Stream.value(NetworkLink.available),
        ),
        apiClientProvider.overrideWith((ref) {
          final client = ApiClient.withTestAdapter(
            config: ref.read(apiConfigProvider),
            authorize: ref.read(productionSessionProvider.notifier).authorize,
            authorizeMenu: ref
                .read(productionSessionProvider.notifier)
                .authorizeOrderTaker,
            adapter: transport,
            allowedOperations: allowed,
            reportFailure: (_, _) {},
          );
          ref.onDispose(client.close);
          return client;
        }),
      ],
    );
    await verify(container, role: role);
    container.listen(menuControllerProvider, (_, _) {});
    return container;
  }

  test('prices parse exactly and use Indian grouping for display', () {
    expect(parseRupees('0'), 0);
    expect(parseRupees(' 000001.09 '), 109);
    expect(parseRupees('.05'), 5);
    expect(parseRupees('100000.00'), maximumMenuPricePaise);
    expect(parseRupees('99999.99'), 9999999);
    for (final invalid in [
      '100000.01',
      '100001',
      '9.009',
      '-1',
      '1e2',
      '1,000',
      '₹3',
      '',
    ]) {
      expect(parseRupees(invalid), isNull, reason: invalid);
    }
    expect(formatMenuPrice(0), '₹0.00');
    expect(formatMenuPrice(maximumMenuPricePaise), '₹1,00,000.00');
    expect(menuPriceInput(109), '1.09');
  });

  test('name bounds are trimmed UTF-8 bytes', () {
    expect(menuNameError(' '), isNotNull);
    expect(menuNameError(' ${List.filled(50, 'é').join()} '), isNull);
    expect(menuNameError(List.filled(51, 'é').join()), isNotNull);
  });

  test('typed response validates wire types and required fields', () {
    final row = menuRow(4, 'Actual', 2200, 1);
    expect(MenuItem.decode({...row, 'active': 0}).active, isFalse);
    for (final invalid in [
      {...row, 'id': '4'},
      {...row, 'id': 0},
      {...row, 'active': true},
      {...row, 'active': 2},
      {...row, 'price_paise': 20.5},
      {...row, 'name': ''},
      {...row, 'created_at': 'unknown'},
      {...row}..remove('created_at'),
    ]) {
      expect(() => MenuItem.decode(invalid), throwsFormatException);
    }
  });

  test('GET and both mutations use exact paths, headers and bodies', () async {
    final fixture = MenuFixtureServer();
    final container = await setup(fixture.transport);
    final repository = container.read(menuRepositoryProvider);
    final listed = await repository.list(CancelToken());
    expect(listed.map((row) => row.id), [4, 7, 9, 11]);
    final added = await repository.create(draft, CancelToken());
    expect(added.active, isTrue);
    expect(added.pricePaise, 0);
    final changed = await repository.update(
      listed.first,
      MenuDraft(name: listed.first.name, pricePaise: 15001, active: false),
      CancelToken(),
    );
    expect(changed.active, isFalse);
    expect(changed.pricePaise, 15001);
    final requests = fixture.transport.requests;
    expect(requests.map((request) => request.method), ['GET', 'POST', 'PATCH']);
    expect(requests.map((request) => request.uri.path), [
      '/api/v1/menu',
      '/api/v1/menu',
      '/api/v1/menu/4',
    ]);
    for (final request in requests) {
      expect(request.uri.hasQuery, isFalse);
      expect(request.headers['Accept'], Headers.jsonContentType);
      expect(request.headers['Authorization'], 'Bearer ${'a' * 64}');
    }
    expect(requests.first.data, isNull);
    expect(requests[1].contentType, Headers.jsonContentType);
    expect(requests[2].contentType, Headers.jsonContentType);
    expect(jsonDecode(fixture.transport.requestBodies[1]!), {
      'name': 'Review addition',
      'price_paise': 0,
    });
    expect(jsonDecode(fixture.transport.requestBodies[2]!), {
      'price_paise': 15001,
      'active': 0,
    });
  });

  test(
    'auth review and read-only gates reject mutations independently',
    () async {
      const write = FoodSetuOperation.createMenuItem;
      const read = FoodSetuOperation.listMenu;
      expect(HostedAuth.review.allows(read), isFalse);
      expect(HostedAuth.review.allows(write), isFalse);
      expect(HostedAuth.menuReadReview.allows(read), isTrue);
      expect(HostedAuth.menuReadReview.allows(write), isFalse);
      expect(
        FoodSetuOperation.values
            .where(HostedAuth.menuManagement.allows)
            .toSet(),
        {
          FoodSetuOperation.register,
          FoodSetuOperation.login,
          FoodSetuOperation.me,
          FoodSetuOperation.logout,
          FoodSetuOperation.listMenu,
          FoodSetuOperation.createMenuItem,
          FoodSetuOperation.updateMenuItem,
        },
      );
      expect(
        HostedAuth.menuReadReview.allows(FoodSetuOperation.listOrders),
        isFalse,
      );
      final fixture = MenuFixtureServer();
      final container = await setup(fixture.transport, allowed: {read});
      final repository = container.read(menuRepositoryProvider);
      expect(await repository.list(CancelToken()), hasLength(4));
      await expectLater(
        repository.create(draft, CancelToken()),
        throwsA(isA<AppFailure>()),
      );
      expect(fixture.transport.requests, hasLength(1));
    },
  );

  test(
    'reactivation uses active 1 and invalid changes never leave the client',
    () async {
      final fixture = MenuFixtureServer();
      final container = await setup(fixture.transport);
      final repository = container.read(menuRepositoryProvider);
      final inactive = (await repository.list(CancelToken()))
          .singleWhere((item) => !item.active);
      final sameFields = MenuDraft(
        name: inactive.name,
        pricePaise: inactive.pricePaise,
      );
      final saved = await repository.update(
        inactive,
        sameFields,
        CancelToken(),
      );
      expect(saved.active, isTrue);
      expect(jsonDecode(fixture.transport.requestBodies.last!), {'active': 1});
      await expectLater(
        repository.update(saved, sameFields, CancelToken()),
        throwsA(
          isA<AppFailure>().having(
            (failure) => failure.kind,
            'kind',
            FailureKind.validation,
          ),
        ),
      );
      expect(fixture.transport.requests.map((request) => request.method), [
        'GET',
        'PATCH',
      ]);
    },
  );

  test('list rejects malformed and duplicate records and distinguishes an empty menu', () async {
    final row = menuRow(1, 'First', 0, 1);
    final fixture = FakeTransport((_) => success([row, row]));
    final container = await setup(fixture);
    await container.read(menuControllerProvider.notifier).refresh();
    expect(
      container.read(menuControllerProvider).failure?.kind,
      FailureKind.invalidResponse,
    );
    expect(container.read(menuControllerProvider).items, isNull);
    final empty = await setup(MenuFixtureServer(mode: 'empty').transport);
    await empty.read(menuControllerProvider.notifier).refresh();
    expect(empty.read(menuControllerProvider).items, isEmpty);
    expect(empty.read(menuControllerProvider).failure, isNull);
  });

  test('only a verified Order Taker can start menu operations', () async {
    final fixture = MenuFixtureServer();
    final container = await setup(fixture.transport, role: StaffRole.chef);
    await container.read(menuControllerProvider.notifier).refresh();
    expect(
      container.read(menuControllerProvider).failure?.kind,
      FailureKind.unauthorized,
    );
    expect(fixture.transport.requests, isEmpty);
  });

  test(
    'Menu grants reject Chef and unverified sessions at the API boundary',
    () async {
      final fixture = MenuFixtureServer();
      final container = await setup(fixture.transport, role: StaffRole.chef);
      final client = container.read(apiClientProvider);
      final session = container.read(productionSessionProvider.notifier);
      Future<void> verifyDenied() async {
        for (final (endpoint, body) in [
          (FoodSetuEndpoint(FoodSetuOperation.listMenu), null),
          (
            FoodSetuEndpoint(FoodSetuOperation.createMenuItem),
            draft.toCreate(),
          ),
          (
            FoodSetuEndpoint(FoodSetuOperation.updateMenuItem, id: 1),
            {'active': 0},
          ),
        ]) {
          await expectLater(
            client.request(endpoint, body: body, decode: (data) => data),
            throwsA(
              isA<AppFailure>().having(
                (failure) => failure.kind,
                'kind',
                FailureKind.unauthorized,
              ),
            ),
          );
        }
      }

      await verifyDenied();
      session.beginVerification();
      await verifyDenied();
      expect(fixture.transport.requests, isEmpty);
    },
  );

  test('403 stays authorized while 401 invalidates session and data', () async {
    var status = 403;
    final adapter = FakeTransport(
      (_) =>
          backendError(status, status == 403 ? 'FORBIDDEN' : 'UNAUTHENTICATED'),
    );
    final container = await setup(adapter);
    final controller = container.read(menuControllerProvider.notifier);
    await controller.refresh();
    expect(
      container.read(menuControllerProvider).failure?.kind,
      FailureKind.forbidden,
    );
    expect(container.read(productionSessionProvider).isVerified, isTrue);
    status = 401;
    await controller.refresh();
    expect(container.read(productionSessionProvider).isVerified, isFalse);
    expect(container.read(menuControllerProvider).items, isNull);
  });

  test('a refresh 401 drops a previously verified menu immediately', () async {
    final expiredRead = Completer<ResponseBody>();
    var reads = 0;
    final adapter = FakeTransport(
      (_) => ++reads == 1 ? success(sampleMenu()) : expiredRead.future,
    );
    final container = await setup(adapter);
    final controller = container.read(menuControllerProvider.notifier);
    await controller.refresh();
    expect(container.read(menuControllerProvider).items, hasLength(4));
    final refresh = controller.refresh();
    expect(container.read(menuControllerProvider).items, hasLength(4));
    expiredRead.complete(backendError(401, 'UNAUTHENTICATED'));
    await refresh;
    expect(container.read(productionSessionProvider).isVerified, isFalse);
    expect(container.read(menuControllerProvider).items, isNull);
  });

  test(
    'disconnect hides cached rows and blocks reads until recovery',
    () async {
      final link = StreamController<NetworkLink>();
      addTearDown(link.close);
      final fixture = MenuFixtureServer();
      final container = await setup(fixture.transport, links: link.stream);
      final controller = container.read(menuControllerProvider.notifier);
      final initial = controller.refresh();
      link.add(NetworkLink.available);
      await initial;
      expect(container.read(menuControllerProvider).items, hasLength(4));
      link.add(NetworkLink.unavailable);
      await container.pump();
      expect(container.read(menuControllerProvider).items, isNull);
      expect(
        container.read(menuControllerProvider).failure?.kind,
        FailureKind.networkUnavailable,
      );
      await controller.refresh();
      expect(fixture.transport.requests, hasLength(1));
      link.add(NetworkLink.available);
      await container.pump();
      await controller.refresh();
      expect(container.read(menuControllerProvider).items, hasLength(4));
      expect(fixture.transport.requests, hasLength(2));
    },
  );

  test('uncertain creation requires a fresh list and acknowledgment; duplicate saves do not send', () async {
    final pending = Completer<ResponseBody>();
    final started = Completer<void>();
    final adapter = FakeTransport((request) {
      if (request.method == 'POST') {
        started.complete();
        return pending.future;
      }
      return success(sampleMenu());
    });
    final container = await setup(adapter);
    final controller = container.read(menuControllerProvider.notifier);
    await controller.refresh();
    final save = controller.save(draft);
    await started.future;
    expect((await controller.save(draft)).outcome, MenuSaveOutcome.rejected);
    pending.complete(backendError(500, 'SERVER_ERROR'));
    expect((await save).outcome, MenuSaveOutcome.uncertain);
    expect(container.read(menuControllerProvider).items, isNull);
    expect((await controller.save(draft)).outcome, MenuSaveOutcome.rejected);
    await controller.refresh();
    expect(container.read(menuControllerProvider).needsReview, isTrue);
    expect((await controller.save(draft)).outcome, MenuSaveOutcome.rejected);
    controller.acknowledgeReview();
    expect(container.read(menuControllerProvider).needsReview, isFalse);
    expect(adapter.requests.map((request) => request.method), [
      'GET',
      'POST',
      'GET',
    ]);
  });

  test(
    'cancelled session generation cannot publish old menu results',
    () async {
      final started = Completer<void>();
      final lateResult = Completer<ResponseBody>();
      final adapter = FakeTransport((_) {
        started.complete();
        return lateResult.future;
      });
      final container = await setup(adapter);
      final firstRequest = container
          .read(menuControllerProvider.notifier)
          .refresh();
      await started.future;
      await container.read(productionSessionProvider.notifier).signOut();
      await verify(container);
      lateResult.complete(success(sampleMenu()));
      await firstRequest;
      expect(container.read(menuControllerProvider).items, isNull);
    },
  );
}
