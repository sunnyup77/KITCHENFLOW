import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum MenuLayout { grid, list }

final menuLayoutProvider = NotifierProvider<MenuLayoutController, MenuLayout>(
  MenuLayoutController.new,
);

class MenuLayoutController extends Notifier<MenuLayout> {
  static const _preferences = MethodChannel('kitchenflow/menu_preferences');
  var _explicitChoice = false;

  bool get _supportsPreferences =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  MenuLayout build() {
    if (_supportsPreferences) unawaited(_restore());
    return MenuLayout.grid;
  }

  Future<void> _restore() async {
    try {
      final choice = await _preferences.invokeMethod<String>('getLayout');
      if (ref.mounted && !_explicitChoice && choice == 'list') {
        state = MenuLayout.list;
      }
    } on PlatformException {
      // Keep the in-memory default if preferences are unavailable.
    } on MissingPluginException {
      // Isolated and non-Android builds have no native preference store.
    }
  }

  Future<void> select(MenuLayout layout) async {
    _explicitChoice = true;
    state = layout;
    if (!_supportsPreferences) return;
    try {
      await _preferences.invokeMethod<void>('setLayout', layout.name);
    } on PlatformException {
      // The choice still applies for this session.
    } on MissingPluginException {
      // The choice still applies for this session.
    }
  }
}
