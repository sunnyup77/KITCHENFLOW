import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'connectivity_state.dart';

final networkLinkProvider = StreamProvider.autoDispose<NetworkLink>(
  (ref) => _networkChanges().distinct(),
);

Stream<NetworkLink> _networkChanges() async* {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    yield NetworkLink.unknown;
    return;
  }
  const channel = EventChannel('kitchenflow/network_link');
  try {
    await for (final signal in channel.receiveBroadcastStream()) {
      yield switch (signal) {
        true => NetworkLink.available,
        false => NetworkLink.unavailable,
        _ => NetworkLink.unknown,
      };
    }
  } on MissingPluginException {
    yield NetworkLink.unknown;
  } on PlatformException {
    yield NetworkLink.unknown;
  }
}
