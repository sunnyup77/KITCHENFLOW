import 'dart:convert';

import '../errors/app_failure.dart';
import 'foodsetu_endpoint.dart';

T decodeApiResponse<T>(
  FoodSetuOperation operation,
  int status,
  String? body,
  T Function(Object?) decodeData,
) {
  final Object? value;
  try {
    value = body == null ? null : jsonDecode(body);
  } on FormatException {
    throw _invalidBody(status);
  }
  if (value is! Map<String, dynamic> ||
      value['success'] is! bool ||
      value['message'] is! String ||
      !value.containsKey('data') ||
      !value.containsKey('error_code')) {
    throw _invalidBody(status);
  }

  final Object? data = value['data'];
  final Object? errorCode = value['error_code'];
  if (value['success'] == false) {
    if (status < 400 ||
        data != null ||
        errorCode is! String ||
        errorCode.isEmpty) {
      throw _invalidBody(status);
    }
    throw AppFailure.fromHttp(
      status,
      code: FoodSetuErrorCode.fromWire(errorCode),
    );
  }
  if (!operation.successCodes.contains(status) ||
      errorCode != null ||
      (data == null) != (operation == FoodSetuOperation.logout)) {
    throw _invalidBody(status);
  }
  try {
    return decodeData(data);
  } on FormatException {
    throw _invalidBody(status);
  } on TypeError {
    throw _invalidBody(status);
  }
}

AppFailure _invalidBody(int status) =>
    status == 401 || (status >= 500 && status < 600)
    ? AppFailure.fromHttp(status)
    : AppFailure(FailureKind.invalidResponse, statusCode: status);
