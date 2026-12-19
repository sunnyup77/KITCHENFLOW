import 'dart:async';

import 'package:kitchenflow/features/orders/order_sounds.dart';

class FakeOrderSoundPlayer implements OrderSoundPlayer {
  final played = <OrderAlertTone>[];
  Completer<SoundPlaybackOutcome>? pending;
  bool hold = false;
  bool fail = false;
  int stops = 0;

  @override
  Future<SoundPlaybackOutcome> play(OrderAlertTone tone) {
    played.add(tone);
    if (fail) return Future.error(StateError('Isolated playback failure'));
    return hold
        ? (pending = Completer<SoundPlaybackOutcome>()).future
        : Future.value(SoundPlaybackOutcome.completed);
  }

  void complete([
    SoundPlaybackOutcome outcome = SoundPlaybackOutcome.completed,
  ]) {
    final result = pending;
    pending = null;
    if (result != null && !result.isCompleted) result.complete(outcome);
  }

  @override
  Future<void> stop() async {
    stops++;
    complete(SoundPlaybackOutcome.stopped);
  }
}
