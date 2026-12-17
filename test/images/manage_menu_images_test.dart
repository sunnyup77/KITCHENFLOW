import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/network/api_client.dart';
import 'package:kitchenflow/core/network/api_client_provider.dart';
import 'package:kitchenflow/core/session/connectivity_state.dart';
import 'package:kitchenflow/core/session/network_link_provider.dart';
import 'package:kitchenflow/core/session/session_controller.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/core/session/session_store.dart';
import 'package:kitchenflow/design/prototype_theme.dart';
import 'package:kitchenflow/features/menu/manage_menu_images.dart';
import 'package:material_ui/material_ui.dart';

import '../core/fake_session_store.dart';
import '../core/fake_transport.dart';
import 'image_fixtures.dart';

const _picker = MethodChannel('kitchenflow/menu_photos');

Future<ProviderContainer> _openGallery(
  WidgetTester tester,
  FakeTransport transport,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(393, 830);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final container = ProviderContainer.test(
    retry: (_, _) => null,
    overrides: [
      sessionStoreProvider.overrideWithValue(TestStore()),
      networkLinkProvider.overrideWith(
        (ref) => Stream.value(NetworkLink.available),
      ),
      apiClientProvider.overrideWith((ref) {
        final session = ref.read(productionSessionProvider.notifier);
        final client = ApiClient.withTestAdapter(
          config: ref.read(apiConfigProvider),
          authorize: session.authorize,
          authorizeMenu: session.authorizeOrderTaker,
          adapter: transport,
          reportFailure: (_, _) {},
        );
        ref.onDispose(client.close);
        return client;
      }),
    ],
  );
  final session = container.read(productionSessionProvider.notifier);
  await session.acceptVerified(
    verificationGeneration: session.beginVerification(),
    accountId: 1,
    role: StaffRole.orderTaker,
    credential: SessionCredential(
      token: 'a' * 64,
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    ),
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: buildPrototypeTheme(Brightness.light),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const ManageMenuImages(menuId: 23, name: 'Fixture dish'),
      ),
    ),
  );
  await tester.pumpAndSettle();
  addTearDown(() {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      _picker,
      null,
    );
    container.dispose();
  });
  return container;
}

Future<void> _chooseFixturePhoto(WidgetTester tester) async {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    _picker,
    (_) async => [
      {'name': 'fixture.png', 'mime': 'image/png', 'bytes': bowlPng},
    ],
  );
  await tester.runAsync(() async {
    await tester.tap(find.text('Add photos'));
    await Future<void>.delayed(const Duration(milliseconds: 125));
  });
  await tester.pumpAndSettle();
}

Future<void> _flushPickerAction(
  WidgetTester tester, {
  required Finder until,
}) async {
  // Image codecs require the real asynchronous zone. The continuation of the
  // picker flow also runs there after the test closes the preview.
  for (var i = 0; i < 25; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 5)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    if (until.evaluate().isNotEmpty) return;
  }
}

void main() {
  testWidgets('selected Android photo opens a visible, dismissible preview', (
    tester,
  ) async {
    final transport = FakeTransport((_) => success({'images': []}));
    final container = await _openGallery(tester, transport);
    await _chooseFixturePhoto(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Preview photos'), findsOneWidget);
    expect(find.text('Upload'), findsOneWidget);
    expect(tester.getSize(find.text('Upload')).height, greaterThan(0));
    await tester.tap(find.text('Cancel'));
    await _flushPickerAction(
      tester,
      until: find.text('Add photos').hitTestable(),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Add photos'))
          .onPressed,
      isNotNull,
    );
    expect(
      transport.requests.every((request) => request.method == 'GET'),
      isTrue,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    container.dispose();
  });

  testWidgets(
    'sending the photo shows processing, then refreshes the gallery',
    (tester) async {
      final response = Completer<ResponseBody>();
      final transport = FakeTransport(
        (request) => request.method == 'POST'
            ? response.future
            : success({'images': []}),
      );
      final container = await _openGallery(tester, transport);
      await _chooseFixturePhoto(tester);
      await tester.tap(find.text('Upload'));
      await _flushPickerAction(tester, until: find.text('Processing images…'));
      await tester.pump(const Duration(milliseconds: 350));
      expect(find.text('Preview photos'), findsNothing);
      expect(find.text('Processing images…'), findsOneWidget);
      expect(transport.requestBodies.last, contains('name="images[]"'));
      expect(transport.requests.last.headers['Authorization'], isNotNull);

      response.complete(success({'images': []}, status: 201));
      await _flushPickerAction(
        tester,
        until: find.text('Add photos').hitTestable(),
      );
      await tester.pumpAndSettle();
      expect(find.text('Gallery updated.'), findsOneWidget);
      expect(transport.requests.map((request) => request.method), [
        'GET',
        'POST',
        'GET',
      ]);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Add photos'),
            )
            .onPressed,
        isNotNull,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );

  testWidgets(
    'uncertain write blocks another attempt until a gallery read succeeds',
    (tester) async {
      final reconciliation = Completer<ResponseBody>();
      var reads = 0;
      final transport = FakeTransport((request) {
        if (request.method == 'POST') {
          throw DioException.receiveTimeout(
            timeout: const Duration(seconds: 30),
            requestOptions: request,
          );
        }
        return ++reads == 2 ? reconciliation.future : success({'images': []});
      });
      final container = await _openGallery(tester, transport);
      await _chooseFixturePhoto(tester);
      await tester.tap(find.text('Upload'));
      await _flushPickerAction(
        tester,
        until: find.text('Checking the gallery…'),
      );
      expect(find.text('Checking the gallery…'), findsOneWidget);
      expect(find.textContaining('took too long'), findsOneWidget);
      expect(find.text('Add photos'), findsNothing);
      reconciliation.complete(backendError(500, 'SERVER_ERROR'));
      await _flushPickerAction(tester, until: find.text('Gallery unavailable'));
      await tester.pumpAndSettle();
      expect(find.text('Gallery unavailable'), findsOneWidget);
      expect(find.text('Add photos'), findsNothing);

      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Add photos'),
            )
            .onPressed,
        isNotNull,
      );
      expect(transport.requests.map((request) => request.method), [
        'GET',
        'POST',
        'GET',
        'GET',
      ]);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );

  testWidgets(
    'a picker that never replies is cancelled and re-enables Add photos',
    (tester) async {
      final transport = FakeTransport((_) => success({'images': []}));
      final container = await _openGallery(tester, transport);
      final pending = Completer<Object?>();
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_picker, (
        call,
      ) async {
        calls.add(call.method);
        if (call.method == 'pick') return pending.future;
        pending.complete(null);
        return null;
      });
      await tester.tap(find.text('Add photos'));
      await tester.pump();
      expect(find.text('Preparing photos…'), findsOneWidget);
      await tester.pump(const Duration(minutes: 3, seconds: 1));
      await tester.pumpAndSettle();
      expect(calls, ['pick', 'cancelPick']);
      expect(
        find.textContaining('Opening the photos took too long'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'Add photos'),
            )
            .onPressed,
        isNotNull,
      );
      expect(transport.requests.map((request) => request.method), ['GET']);
      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
    },
  );
}
