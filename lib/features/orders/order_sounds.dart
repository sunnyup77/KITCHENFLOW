import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';
import 'order_repository.dart';

enum OrderAlertTone {
  newOrder('New order received', 'assets/sounds/new order incoming.mp3'),
  ready('Order ready to serve', 'assets/sounds/order ready to serve.mp3'),
  cancelled('Order cancelled', 'assets/sounds/order canceled.mp3'),
  placed('Order successfully placed', 'assets/sounds/order placed.mp3'),
  rejected('Order rejected', 'assets/sounds/order rejected.mp3');

  const OrderAlertTone(this.label, this.asset);
  final String label;
  final String asset;

  static List<OrderAlertTone> forRole(StaffRole role) => switch (role) {
    StaffRole.chef => [newOrder, cancelled],
    StaffRole.orderTaker => [ready, rejected, placed],
  };
}

final orderSoundStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage(
    aOptions: AndroidOptions(storageNamespace: 'kitchenflow_order_preferences'),
  );
});

final orderSoundPreferenceProvider =
    AsyncNotifierProvider.autoDispose<OrderSoundPreference, bool>(
      OrderSoundPreference.new,
    );

class OrderSoundPreference extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final key = _soundKey(ref.watch(productionSessionProvider));
    if (key == null) return false;
    return await ref.watch(orderSoundStorageProvider).read(key: key) != 'off';
  }

  Future<bool> setEnabled(bool enabled) async {
    final session = ref.read(productionSessionProvider);
    final key = _soundKey(session);
    final previous = state.asData?.value;
    if (key == null || previous == null) return false;
    final storage = ref.read(orderSoundStorageProvider);
    state = const AsyncLoading();
    var saved = false;
    try {
      await storage.write(key: key, value: enabled ? 'on' : 'off');
      saved = true;
      return true;
    } on PlatformException {
      return false;
    } finally {
      if (ref.mounted &&
          ref.read(productionSessionProvider).generation ==
              session.generation) {
        state = AsyncData(saved ? enabled : previous);
      }
    }
  }
}

String? _soundKey(SessionState session) {
  if (!session.isVerified ||
      session.accountId == null ||
      session.role == null) {
    return null;
  }
  return 'order-sound-${session.accountId}-${session.role!.wireName}';
}

enum SoundPlaybackOutcome { completed, muted, busy, unavailable, stopped }

abstract interface class OrderSoundPlayer {
  Future<SoundPlaybackOutcome> play(OrderAlertTone tone);
  Future<void> stop();
}

class AndroidOrderSoundPlayer implements OrderSoundPlayer {
  static const _channel = MethodChannel('kitchenflow/order_audio');
  bool _active = false;
  int _serial = 0;

  @override
  Future<SoundPlaybackOutcome> play(OrderAlertTone tone) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return SoundPlaybackOutcome.unavailable;
    }
    if (_active) return SoundPlaybackOutcome.busy;
    _active = true;
    final serial = ++_serial;
    try {
      final result = await _channel
          .invokeMethod<String>('play', tone.name)
          .timeout(const Duration(seconds: 35));
      return SoundPlaybackOutcome.values.firstWhere(
        (value) => value.name == result,
        orElse: () => SoundPlaybackOutcome.unavailable,
      );
    } on TimeoutException {
      await stop();
    } on PlatformException {
      // Keep audio errors independent from operational and visual feedback.
    } on MissingPluginException {
      // The Android-only player has no plugin on other test targets.
    } finally {
      if (serial == _serial) _active = false;
    }
    return SoundPlaybackOutcome.unavailable;
  }

  @override
  Future<void> stop() async {
    if (!_active || kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _active = false;
    ++_serial;
    try {
      await _channel
          .invokeMethod<void>('stop')
          .timeout(const Duration(seconds: 2));
    } on PlatformException {
      // Audio cleanup must never block session cleanup.
    } on MissingPluginException {
      // Other platforms do not register this channel.
    } on TimeoutException {
      // Native lifecycle cleanup also releases the player.
    }
  }
}

final orderSoundPlayerProvider = Provider<OrderSoundPlayer>(
  (ref) => AndroidOrderSoundPlayer(),
);

class OrderAudioState {
  const OrderAudioState({this.tone, this.preview = false, this.outcome});
  final OrderAlertTone? tone;
  final bool preview;
  final SoundPlaybackOutcome? outcome;
}

final orderAudioProvider =
    NotifierProvider.autoDispose<OrderAudioController, OrderAudioState>(
      OrderAudioController.new,
    );

/// One account-bound playback lane for both foreground events and previews.
class OrderAudioController extends Notifier<OrderAudioState> {
  int _serial = 0;
  final _placedIds = <int>{};
  final _pendingTones = <OrderAlertTone>{};

  @override
  OrderAudioState build() {
    ref.watch(productionSessionProvider.select((value) => value.generation));
    final player = ref.watch(orderSoundPlayerProvider);
    _serial++;
    _placedIds.clear();
    _pendingTones.clear();
    ref.onDispose(() => unawaited(player.stop()));
    return const OrderAudioState();
  }

  Future<SoundPlaybackOutcome> play(
    OrderAlertTone tone, {
    bool preview = false,
  }) async {
    if (!ref.mounted) return SoundPlaybackOutcome.stopped;
    final session = ref.read(productionSessionProvider);
    if (!session.isVerified ||
        session.role == null ||
        !OrderAlertTone.forRole(session.role!).contains(tone)) {
      return SoundPlaybackOutcome.unavailable;
    }
    if (state.tone != null) return SoundPlaybackOutcome.busy;
    if (!preview &&
        ref.read(orderSoundPreferenceProvider).asData?.value != true) {
      return SoundPlaybackOutcome.muted;
    }
    final serial = ++_serial;
    state = OrderAudioState(tone: tone, preview: preview);
    var outcome = SoundPlaybackOutcome.unavailable;
    try {
      outcome = await ref.read(orderSoundPlayerProvider).play(tone);
      return outcome;
    } catch (_) {
      return outcome;
    } finally {
      if (ref.mounted && serial == _serial) {
        state = OrderAudioState(outcome: outcome, preview: preview);
        scheduleMicrotask(() => unawaited(_playNext()));
      }
    }
  }

  Future<void> placed(RestaurantOrder order) async {
    if (!ref.mounted) return;
    final session = ref.read(productionSessionProvider);
    if (!session.isVerified ||
        session.role != StaffRole.orderTaker ||
        order.creator != session.accountId ||
        !_placedIds.add(order.id)) {
      return;
    }
    notify([OrderAlertTone.placed]);
  }

  /// Coalesce pending event types and serialize them with manual previews.
  /// Repeated polling is deduplicated upstream by order ID and revision.
  void notify(Iterable<OrderAlertTone> tones) {
    if (!ref.mounted) return;
    final session = ref.read(productionSessionProvider);
    if (!session.isVerified ||
        session.role == null ||
        ref.read(orderSoundPreferenceProvider).asData?.value != true) {
      return;
    }
    _pendingTones.addAll(
      tones.where(OrderAlertTone.forRole(session.role!).contains),
    );
    unawaited(_playNext());
  }

  Future<void> _playNext() async {
    if (!ref.mounted || state.tone != null || _pendingTones.isEmpty) return;
    if (ref.read(orderSoundPreferenceProvider).asData?.value != true) {
      _pendingTones.clear();
      return;
    }
    final tone = _pendingTones.first;
    _pendingTones.remove(tone);
    await play(tone);
  }

  Future<void> stop({
    bool previewOnly = false,
    bool automaticOnly = false,
  }) async {
    if (!ref.mounted) return;
    if (previewOnly && !state.preview) return;
    if (automaticOnly && state.preview) {
      _pendingTones.clear();
      return;
    }
    final serial = ++_serial;
    if (!previewOnly) _pendingTones.clear();
    state = const OrderAudioState();
    await ref.read(orderSoundPlayerProvider).stop();
    if (previewOnly && ref.mounted && serial == _serial) unawaited(_playNext());
  }
}
