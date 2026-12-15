import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

const _metadata = MethodChannel('kitchenflow/app_metadata');

final appVersionProvider = FutureProvider<String?>((ref) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;

  try {
    return await _metadata.invokeMethod<String>('getVersion');
  } on MissingPluginException {
    return null;
  } on PlatformException {
    return null;
  }
});
