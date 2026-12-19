import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/session/session_controller.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/core/session/session_store.dart';
import 'package:kitchenflow/design/prototype_theme.dart';
import 'package:kitchenflow/features/orders/order_notifications.dart';
import 'package:kitchenflow/features/orders/order_repository.dart';
import 'package:kitchenflow/features/orders/order_sync.dart';
import 'package:material_ui/material_ui.dart';

import 'core/fake_order_sound_player.dart';
import 'core/fake_session_store.dart';

ProviderContainer fixture(FakeOrderSoundPlayer player) =>
    ProviderContainer.test(
      overrides: [
        sessionStoreProvider.overrideWithValue(TestStore()),
        orderSoundPlayerProvider.overrideWithValue(player),
      ],
    );

Future<void> signIn(
  ProviderContainer container,
  StaffRole role, {
  int id = 7,
}) async {
  final session = container.read(productionSessionProvider.notifier);
  await session.acceptVerified(
    verificationGeneration: session.beginVerification(),
    accountId: id,
    role: role,
    credential: SessionCredential(
      token: 'f' * 64,
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    ),
  );
}

RestaurantOrder order({int id = 46, int owner = 7}) => RestaurantOrder.decode({
  'id': id,
  'created_by': owner,
  'client_order_id': '66a1a8ea-1858-491c-9e9c-bf8bee57aae9',
  'total_paise': 100,
  'status': 'NEW',
  'notes': 'Table: 4',
  'revision': 1,
  'created_at': '2030-01-02T10:30:00Z',
  'updated_at': '2030-01-02T10:30:00Z',
  'status_note': '',
  'items': [
    {
      'menu_item_id': 23,
      'name': 'Fixture dish',
      'quantity': 1,
      'notes': '',
      'price_paise': 100,
    },
  ],
}, StaffRole.orderTaker);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'All five supplied files are bundled byte-for-byte with the event mapping',
    () async {
      expect(OrderAlertTone.values.map((tone) => tone.asset).toSet(), {
        'assets/sounds/new order incoming.mp3',
        'assets/sounds/order ready to serve.mp3',
        'assets/sounds/order canceled.mp3',
        'assets/sounds/order placed.mp3',
        'assets/sounds/order rejected.mp3',
      });
      for (final tone in OrderAlertTone.values) {
        final data = await rootBundle.load(tone.asset);
        expect(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          orderedEquals(await File(tone.asset).readAsBytes()),
        );
      }
      final item = order();
      expect(
        orderAlertTone([
          (order: item, kind: OrderNoticeKind.cancelled),
        ], enabled: true),
        OrderAlertTone.cancelled,
      );
      expect(
        orderAlertTone([
          (order: item, kind: OrderNoticeKind.rejected),
        ], enabled: true),
        OrderAlertTone.rejected,
      );
      expect(
        orderAlertTone([
          (order: item, kind: OrderNoticeKind.preparing),
        ], enabled: true),
        isNull,
      );
      expect(
        orderAlertTone([
          (order: item, kind: OrderNoticeKind.ready),
        ], enabled: false),
        isNull,
      );
    },
  );

  test(
    'Manual previews work when notifications are off and never overlap',
    () async {
      final player = FakeOrderSoundPlayer()..hold = true;
      final container = fixture(player);
      await signIn(container, StaffRole.chef);
      final audioSub = container.listen(orderAudioProvider, (_, _) {});
      final prefSub = container.listen(orderSoundPreferenceProvider, (_, _) {});
      await container.read(orderSoundPreferenceProvider.future);
      await container
          .read(orderSoundPreferenceProvider.notifier)
          .setEnabled(false);
      final audio = container.read(orderAudioProvider.notifier);
      expect(
        await audio.play(OrderAlertTone.newOrder),
        SoundPlaybackOutcome.muted,
      );
      final preview = audio.play(OrderAlertTone.newOrder, preview: true);
      expect(container.read(orderAudioProvider).tone, OrderAlertTone.newOrder);
      expect(
        await audio.play(OrderAlertTone.cancelled, preview: true),
        SoundPlaybackOutcome.busy,
      );
      expect(player.played, [OrderAlertTone.newOrder]);
      await audio.stop();
      expect(await preview, SoundPlaybackOutcome.stopped);
      expect(container.read(orderAudioProvider).tone, isNull);
      expect(
        await audio.play(OrderAlertTone.ready, preview: true),
        SoundPlaybackOutcome.unavailable,
      );
      audioSub.close();
      prefSub.close();
    },
  );

  test(
    'Distinct events queue behind preview and repeated pending types coalesce',
    () async {
      final player = FakeOrderSoundPlayer()..hold = true;
      final container = fixture(player);
      await signIn(container, StaffRole.chef);
      final sub = container.listen(orderAudioProvider, (_, _) {});
      final prefs = container.listen(orderSoundPreferenceProvider, (_, _) {});
      await container.read(orderSoundPreferenceProvider.future);
      final audio = container.read(orderAudioProvider.notifier);
      final preview = audio.play(OrderAlertTone.newOrder, preview: true);
      audio.notify([
        OrderAlertTone.cancelled,
        OrderAlertTone.cancelled,
        OrderAlertTone.ready,
      ]);
      expect(player.played, [OrderAlertTone.newOrder]);
      player.complete();
      await preview;
      await Future<void>.delayed(Duration.zero);
      expect(player.played, [
        OrderAlertTone.newOrder,
        OrderAlertTone.cancelled,
      ]);
      await audio.stop();
      sub.close();
      prefs.close();
    },
  );

  test(
    'Placement confirmation sounds once for the verified owner only',
    () async {
      final player = FakeOrderSoundPlayer();
      final container = fixture(player);
      await signIn(container, StaffRole.orderTaker);
      final sub = container.listen(orderAudioProvider, (_, _) {});
      final prefs = container.listen(orderSoundPreferenceProvider, (_, _) {});
      await container.read(orderSoundPreferenceProvider.future);
      final audio = container.read(orderAudioProvider.notifier);
      await audio.placed(order());
      await Future<void>.delayed(Duration.zero);
      await audio.placed(order());
      await audio.placed(order(id: 47, owner: 8));
      expect(player.played, [OrderAlertTone.placed]);
      await container
          .read(orderSoundPreferenceProvider.notifier)
          .setEnabled(false);
      await audio.placed(order(id: 48));
      await container
          .read(orderSoundPreferenceProvider.notifier)
          .setEnabled(true);
      await audio.placed(order(id: 48));
      expect(player.played, [OrderAlertTone.placed]);
      sub.close();
      prefs.close();
    },
  );

  test(
    'Account changes stop playback and errors always release the lane',
    () async {
      final player = FakeOrderSoundPlayer()..hold = true;
      final container = fixture(player);
      await signIn(container, StaffRole.chef);
      final sub = container.listen(orderAudioProvider, (_, _) {});
      final preview = container
          .read(orderAudioProvider.notifier)
          .play(OrderAlertTone.newOrder, preview: true);
      await signIn(container, StaffRole.orderTaker, id: 8);
      expect(container.read(orderAudioProvider).tone, isNull);
      expect(await preview, SoundPlaybackOutcome.stopped);
      player.fail = true;
      final audio = container.read(orderAudioProvider.notifier);
      expect(
        await audio.play(OrderAlertTone.rejected, preview: true),
        SoundPlaybackOutcome.unavailable,
      );
      expect(container.read(orderAudioProvider).tone, isNull);
      player.fail = false;
      player.hold = false;
      expect(
        await audio.play(OrderAlertTone.ready, preview: true),
        SoundPlaybackOutcome.completed,
      );
      sub.close();
    },
  );

  for (final previewOnly in [true, false]) {
    test(
      'Stopping preview preserves events only while foreground: $previewOnly',
      () async {
        final player = FakeOrderSoundPlayer()..hold = true;
        final container = fixture(player);
        await signIn(container, StaffRole.chef);
        final sub = container.listen(orderAudioProvider, (_, _) {});
        final preferences = container.listen(
          orderSoundPreferenceProvider,
          (_, _) {},
        );
        await container.read(orderSoundPreferenceProvider.future);
        final audio = container.read(orderAudioProvider.notifier);
        final preview = audio.play(OrderAlertTone.newOrder, preview: true);
        audio.notify([OrderAlertTone.cancelled]);
        await audio.stop(previewOnly: previewOnly);
        await preview;
        await Future<void>.delayed(Duration.zero);
        expect(
          player.played,
          previewOnly
              ? [OrderAlertTone.newOrder, OrderAlertTone.cancelled]
              : [OrderAlertTone.newOrder],
        );
        await audio.stop();
        sub.close();
        preferences.close();
      },
    );
  }

  for (final role in StaffRole.values) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'Sound settings for $role in $brightness preserve playing state on rotation',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(320, 900);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final player = FakeOrderSoundPlayer()..hold = true;
          final container = fixture(player);
          await signIn(container, role);
          await tester.pumpWidget(
            UncontrolledProviderScope(
              container: container,
              child: MaterialApp(
                theme: buildPrototypeTheme(brightness),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: const TextScaler.linear(1.5)),
                  child: child!,
                ),
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: OrderSoundSettings(role: role),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(find.text('Notification Sounds'), findsOneWidget);
          final tones = OrderAlertTone.forRole(role);
          for (final tone in OrderAlertTone.values) {
            expect(
              find.text(tone.label),
              tones.contains(tone) ? findsOneWidget : findsNothing,
            );
          }
          final preview = find.byTooltip('Preview ${tones.first.label}');
          await tester.ensureVisible(preview);
          await tester.pump();
          await tester.tap(preview);
          await tester.pump();
          expect(find.text('Playing: ${tones.first.label}'), findsOneWidget);
          tester.view.physicalSize = const Size(900, 360);
          await tester.pump();
          expect(player.played, [tones.first]);
          expect(find.text('Playing: ${tones.first.label}'), findsOneWidget);
          player.complete();
          await tester.pump();
          expect(find.text('Playing: ${tones.first.label}'), findsNothing);
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump();
          container.dispose();
        },
      );
    }
  }
}
