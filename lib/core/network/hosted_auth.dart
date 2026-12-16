import 'package:flutter/foundation.dart';

import 'foodsetu_endpoint.dart';

enum HostedAuth {
  disabled,
  review,
  menuReadReview,
  menuManagement;

  static HostedAuth get forCurrentBuild {
    if (kIsWeb ||
        !kDebugMode ||
        defaultTargetPlatform != TargetPlatform.android ||
        !const bool.fromEnvironment('KITCHENFLOW_HOSTED_AUTH_REVIEW')) {
      return disabled;
    }
    if (!const bool.fromEnvironment('KITCHENFLOW_HOSTED_MENU_READ_REVIEW')) {
      return review;
    }
    return const bool.fromEnvironment('KITCHENFLOW_HOSTED_MENU_MUTATION_REVIEW')
        ? menuManagement
        : menuReadReview;
  }

  bool allows(FoodSetuOperation operation) => switch (operation) {
    FoodSetuOperation.register ||
    FoodSetuOperation.login ||
    FoodSetuOperation.me ||
    FoodSetuOperation.logout => this != disabled,
    FoodSetuOperation.listMenu =>
      this == menuReadReview || this == menuManagement,
    FoodSetuOperation.createMenuItem ||
    FoodSetuOperation.updateMenuItem => this == menuManagement,
    _ => false,
  };
}
