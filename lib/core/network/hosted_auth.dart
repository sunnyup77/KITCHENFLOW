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
    FoodSetuOperation.listImages || FoodSetuOperation.imageFile =>
      this != disabled &&
          const bool.fromEnvironment('KITCHENFLOW_HOSTED_IMAGE_READ_REVIEW'),
    FoodSetuOperation.uploadImages ||
    FoodSetuOperation.editImage ||
    FoodSetuOperation.deleteImage ||
    FoodSetuOperation.replaceImage ||
    FoodSetuOperation.selectImageCover ||
    FoodSetuOperation.reorderImages =>
      this != disabled &&
          const bool.fromEnvironment('KITCHENFLOW_HOSTED_IMAGE_READ_REVIEW') &&
          const bool.fromEnvironment(
            'KITCHENFLOW_HOSTED_IMAGE_MUTATION_REVIEW',
          ),
    FoodSetuOperation.createOrder =>
      this != disabled &&
          const bool.fromEnvironment('KITCHENFLOW_HOSTED_ORDER_CREATE_REVIEW'),
    FoodSetuOperation.listOrders || FoodSetuOperation.orderDetails =>
      this != disabled &&
          const bool.fromEnvironment('KITCHENFLOW_HOSTED_ORDER_READ_REVIEW'),
    FoodSetuOperation.updateOrderStatus =>
      this != disabled &&
          const bool.fromEnvironment('KITCHENFLOW_HOSTED_ORDER_READ_REVIEW') &&
          const bool.fromEnvironment('KITCHENFLOW_HOSTED_ORDER_STATUS_REVIEW'),
  };
}
