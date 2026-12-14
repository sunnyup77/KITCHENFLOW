import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/app/prototype_session.dart';
import 'package:kitchenflow/core/config/api_config.dart';
import 'package:kitchenflow/core/errors/app_failure.dart';
import 'package:kitchenflow/core/network/api_client.dart';
import 'package:kitchenflow/core/network/api_client_provider.dart';
import 'package:kitchenflow/core/network/foodsetu_endpoint.dart';
import 'package:kitchenflow/core/session/connectivity_state.dart';
import 'package:kitchenflow/core/session/session_controller.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/core/session/session_store.dart';

import 'fake_transport.dart';

class TestStore implements SessionStore {
  SessionCredential? saved;
  int deletes = 0;
  bool failRead = false;
  bool failWrite = false;
  bool failDelete = false;
  Future<void> Function()? beforeWrite;

  @override
  Future<SessionCredential?> read() async {
    if (failRead) throw StateError('Fixture private storage failure');
    return saved;
  }

  @override
  Future<void> write(SessionCredential credential) async {
    await beforeWrite?.call();
    if (failWrite) throw StateError('Fixture private storage failure');
    saved = credential;
  }

  @override
  Future<void> delete() async {
    deletes++;
    if (failDelete) throw StateError('Fixture private storage failure');
    saved = null;
  }
}

Matcher failure(FailureKind kind) =>
    isA<AppFailure>().having((failure) => failure.kind, 'kind', kind);

void main() {
  final initialTime = DateTime.utc(2026, 12, 14);
  late DateTime now;
  late TestStore store;
  late ProviderContainer container;
  late SessionController session;

  SessionState current() => container.read(productionSessionProvider);

  SessionCredential token([String digit = 'a']) => SessionCredential(
    token: digit * 64,
    expiresAt: initialTime.add(const Duration(hours: 1)),
  );

  Future<void> verify(int accountId, SessionCredential credential) =>
      session.acceptVerified(
        verificationGeneration: session.beginVerification(),
        accountId: accountId,
        credential: credential,
      );

  setUp(() {
    now = initialTime;
    store = TestStore();
    container = ProviderContainer.test(
      overrides: [
        sessionStoreProvider.overrideWithValue(store),
        sessionClockProvider.overrideWithValue(() => now),
      ],
    );
    session = container.read(productionSessionProvider.notifier);
  });

  test(
    'restored credential remains unverified until identity is accepted',
    () async {
      store.saved = token();
      final candidate = (await session.readCandidate())!;
      expect(current().status, SessionStatus.unverified);
      expect(current().accountId, isNull);
      expect(session.authorize(() {}), isNull);

      await session.acceptVerified(
        verificationGeneration: candidate.generation,
        accountId: 7,
        credential: candidate.credential,
      );
      expect(current().status, SessionStatus.verified);
      expect(current().accountId, 7);
      final request = session.authorize(() {})!;
      expect(request.bearerToken, token().token);
      expect(request.isCurrent, isTrue);
      request.release();
    },
  );

  test('demo selection does not authorize production requests', () async {
    container.read(prototypeSessionProvider.notifier).enter(PrototypeRole.chef);
    expect(current().status, SessionStatus.signedOut);
    expect(session.authorize(() {}), isNull);
    final config = ApiConfig(connectTimeout: const Duration(seconds: 3));
    final isolated = ProviderContainer.test(
      overrides: [apiConfigProvider.overrideWithValue(config)],
    );
    expect(isolated.read(apiConfigProvider), same(config));
    await expectLater(
      isolated
          .read(apiClientProvider)
          .request(
            FoodSetuEndpoint(FoodSetuOperation.me),
            decode: (data) => data,
          ),
      throwsA(failure(FailureKind.networkDisabled)),
    );
  });

  test('expired stored credentials are removed and never authorized', () async {
    store.saved = token();
    now = initialTime.add(const Duration(hours: 1));
    expect(await session.readCandidate(), isNull);
    expect(current().status, SessionStatus.expired);
    expect(store.saved, isNull);
    expect(session.authorize(() {}), isNull);
  });

  test(
    'expired active session immediately blocks protected requests',
    () async {
      await verify(1, token());
      final request = session.authorize(() {})!;
      now = initialTime.add(const Duration(hours: 1));
      expect(request.isCurrent, isFalse);
      expect(current().status, SessionStatus.expired);
      expect(session.authorize(() {}), isNull);
    },
  );

  test(
    'read and write failures are typed and access remains blocked',
    () async {
      store.failRead = true;
      await expectLater(
        session.readCandidate(),
        throwsA(failure(FailureKind.storage)),
      );
      expect(current().status, SessionStatus.verificationUnavailable);
      store.failWrite = true;
      await expectLater(
        verify(1, token()),
        throwsA(failure(FailureKind.storage)),
      );
      expect(current().status, SessionStatus.verificationUnavailable);
      expect(current().accountId, isNull);
      expect(session.authorize(() {}), isNull);
    },
  );

  test(
    'cleanup failure blocks access and restoration until deletion succeeds',
    () async {
      await verify(1, token());
      var cancelled = false;
      final request = session.authorize(() => cancelled = true)!;
      store.failDelete = true;

      await session.signOut();
      expect(cancelled, isTrue);
      expect(current().status, SessionStatus.signedOut);
      expect(current().failure?.kind, FailureKind.storage);
      expect(current().accountId, isNull);
      expect(request.isCurrent, isFalse);
      expect(session.authorize(() {}), isNull);
      await expectLater(
        session.readCandidate(),
        throwsA(failure(FailureKind.storage)),
      );

      store.failDelete = false;
      await session.signOut();
      expect(current().failure, isNull);
      expect(await session.readCandidate(), isNull);
    },
  );

  test(
    'concurrent unauthorized responses invalidate one generation once',
    () async {
      await verify(1, token());
      final generation = current().generation;
      final started = Completer<void>();
      final responses = [Completer<ResponseBody>(), Completer<ResponseBody>()];
      var count = 0;
      final transport = FakeTransport((_) {
        final response = responses[count++];
        if (count == 2) started.complete();
        return response.future;
      });
      final api = ApiClient.withTestAdapter(
        config: ApiConfig(),
        authorize: session.authorize,
        adapter: transport,
      );
      addTearDown(api.close);
      final endpoint = FoodSetuEndpoint(FoodSetuOperation.me);
      final first = expectLater(
        api.request(endpoint, decode: (data) => data),
        throwsA(failure(FailureKind.unauthorized)),
      );
      final second = expectLater(
        api.request(endpoint, decode: (data) => data),
        throwsA(failure(FailureKind.cancelled)),
      );
      await started.future;
      responses[0].complete(backendError(401, 'UNAUTHENTICATED'));
      await first;
      responses[1].complete(backendError(401, 'UNAUTHENTICATED'));
      await second;
      expect(current().status, SessionStatus.expired);
      expect(current().generation, generation + 1);
      expect(store.deletes, 1);
    },
  );

  test(
    'a late response and authorization from the prior account are obsolete',
    () async {
      await verify(1, token());
      final previous = session.authorize(() {})!;
      final started = Completer<void>();
      final transportResult = Completer<ResponseBody>();
      final api = ApiClient.withTestAdapter(
        config: ApiConfig(),
        authorize: session.authorize,
        adapter: FakeTransport((_) {
          started.complete();
          return transportResult.future;
        }),
      );
      addTearDown(api.close);
      final outcome = expectLater(
        api.request(
          FoodSetuEndpoint(FoodSetuOperation.me),
          decode: (data) => data,
        ),
        throwsA(failure(FailureKind.cancelled)),
      );
      await started.future;
      await session.signOut();
      await verify(2, token('b'));
      transportResult.complete(success({'id': 1}));
      await outcome;
      previous.expireSession();
      expect(current().accountId, 2);
      expect(current().status, SessionStatus.verified);
      expect(store.saved?.token, token('b').token);
      expect(previous.isCurrent, isFalse);
    },
  );

  test(
    'sign-out serializes deletion after a pending credential write',
    () async {
      final writing = Completer<void>();
      final finishWrite = Completer<void>();
      store.beforeWrite = () {
        writing.complete();
        return finishWrite.future;
      };
      final accepting = verify(1, token());
      await writing.future;
      final signingOut = session.signOut();
      expect(current().status, SessionStatus.signedOut);
      finishWrite.complete();
      await accepting;
      await signingOut;
      expect(store.saved, isNull);
      expect(session.authorize(() {}), isNull);
    },
  );

  test(
    'provider disposal cancels active work and closes the injected client',
    () async {
      final isolated = ProviderContainer(
        overrides: [
          sessionStoreProvider.overrideWithValue(store),
          sessionClockProvider.overrideWithValue(() => now),
        ],
      );
      final controller = isolated.read(productionSessionProvider.notifier);
      final client = isolated.read(apiClientProvider);
      await controller.acceptVerified(
        verificationGeneration: controller.beginVerification(),
        accountId: 1,
        credential: token(),
      );
      var cancelled = false;
      final request = controller.authorize(() => cancelled = true)!;
      isolated.dispose();
      expect(cancelled, isTrue);
      expect(request.isCurrent, isFalse);
      await expectLater(
        client.request(
          FoodSetuEndpoint(FoodSetuOperation.me),
          decode: (data) => data,
        ),
        throwsA(failure(FailureKind.cancelled)),
      );
    },
  );

  test(
    'connectivity and verified session are both required for operations',
    () async {
      const connected = ConnectivityState(
        link: NetworkLink.available,
        backend: BackendAvailability.reachable,
      );
      expect(connected.allowsOperationalAccess(current()), isFalse);
      await verify(1, token());
      expect(connected.allowsOperationalAccess(current()), isTrue);
      const linkOnly = ConnectivityState(link: NetworkLink.available);
      expect(linkOnly.allowsOperationalAccess(current()), isFalse);
      const offline = ConnectivityState(link: NetworkLink.unavailable);
      expect(offline.allowsOperationalAccess(current()), isFalse);
      expect(offline.failure?.kind, FailureKind.networkUnavailable);
    },
  );
}
