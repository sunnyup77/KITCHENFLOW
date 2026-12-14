import 'package:flutter/foundation.dart';

import 'foodsetu_endpoint.dart';

enum HostedAuth {
  disabled,
  review;

  static HostedAuth get forCurrentBuild {
    if (kIsWeb ||
        !kDebugMode ||
        defaultTargetPlatform != TargetPlatform.android ||
        !const bool.fromEnvironment('KITCHENFLOW_HOSTED_AUTH_REVIEW')) {
      return disabled;
    }
    return review;
  }

  bool allows(FoodSetuOperation operation) => switch (operation) {
    FoodSetuOperation.register ||
    FoodSetuOperation.login ||
    FoodSetuOperation.me ||
    FoodSetuOperation.logout => this != disabled,
    _ => false,
  };
}
