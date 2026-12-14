import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../errors/app_failure.dart';
import '../network/foodsetu_endpoint.dart';

typedef FailureReporter = void Function(
  AppFailure failure,
  FoodSetuOperation operation,
);

void reportApiFailure(AppFailure failure, FoodSetuOperation operation) {
  final status = failure.statusCode;
  final code = failure.code;
  _report(
    [
      operation.name,
      failure.kind.name,
      if (status != null) status.toString(),
      if (code != null) code.wireName,
    ].join(' '),
  );
}

void installUnhandledErrorReporting() {
  ErrorWidget.builder = (_) => const Center(
    child: Text('Something went wrong.', textDirection: TextDirection.ltr),
  );
  FlutterError.onError = (_) =>
      _report('Unhandled Flutter error', critical: true);
  PlatformDispatcher.instance.onError = (_, _) {
    _report('Unhandled platform error', critical: true);
    return true;
  };
}

void _report(String event, {bool critical = false}) {
  if (critical || kDebugMode) developer.log(event, name: 'KitchenFlow');
}
