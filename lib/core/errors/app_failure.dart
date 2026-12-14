enum FailureKind {
  networkDisabled,
  invalidDestination,
  networkUnavailable,
  transport,
  connectionTimeout,
  receiveTimeout,
  sendTimeout,
  cancelled,
  unauthorized,
  forbidden,
  invalidRequest,
  validation,
  notFound,
  payloadTooLarge,
  conflict,
  staleRevision,
  rateLimited,
  server,
  invalidResponse,
  storage,
  unexpected,
}

enum FoodSetuErrorCode {
  invalidJson('INVALID_JSON'),
  unauthenticated('UNAUTHENTICATED'),
  forbidden('FORBIDDEN'),
  transitionForbidden('TRANSITION_FORBIDDEN'),
  httpsRequired('HTTPS_REQUIRED'),
  notFound('NOT_FOUND'),
  conflict('CONFLICT'),
  staleRevision('STALE_REVISION'),
  payloadTooLarge('PAYLOAD_TOO_LARGE'),
  validationError('VALIDATION_ERROR'),
  rateLimited('RATE_LIMITED'),
  serverError('SERVER_ERROR');

  const FoodSetuErrorCode(this.wireName);

  final String wireName;

  static FoodSetuErrorCode? fromWire(String value) {
    for (final code in values) {
      if (code.wireName == value) return code;
    }
    return null;
  }
}

final class AppFailure implements Exception {
  const AppFailure(this.kind, {this.statusCode, this.code});

  final FailureKind kind;
  final int? statusCode;
  final FoodSetuErrorCode? code;

  factory AppFailure.fromHttp(int status, {FoodSetuErrorCode? code}) =>
      AppFailure(
        switch (status) {
          400 => FailureKind.invalidRequest,
          401 => FailureKind.unauthorized,
          403 => FailureKind.forbidden,
          404 => FailureKind.notFound,
          409 when code == FoodSetuErrorCode.staleRevision =>
            FailureKind.staleRevision,
          409 => FailureKind.conflict,
          413 => FailureKind.payloadTooLarge,
          422 => FailureKind.validation,
          429 => FailureKind.rateLimited,
          >= 500 && < 600 => FailureKind.server,
          _ => FailureKind.invalidResponse,
        },
        statusCode: status,
        code: code,
      );

  String? get userMessage {
    if (code == FoodSetuErrorCode.httpsRequired) {
      return 'The service requires a secure connection.';
    }
    if (code == FoodSetuErrorCode.transitionForbidden) {
      return 'This order cannot move to that status.';
    }
    return switch (kind) {
      FailureKind.networkDisabled =>
        'Service access is unavailable in this build.',
      FailureKind.invalidDestination =>
        'Could not connect securely to the service.',
      FailureKind.networkUnavailable => 'Check your connection and try again.',
      FailureKind.transport => 'Could not reach the service. Try again.',
      FailureKind.connectionTimeout =>
        'Connecting to the service took too long.',
      FailureKind.receiveTimeout => 'The service took too long to respond.',
      FailureKind.sendTimeout => 'Sending the request took too long.',
      FailureKind.cancelled => null,
      FailureKind.unauthorized => 'Sign in to continue.',
      FailureKind.forbidden => 'You do not have permission to do that.',
      FailureKind.invalidRequest => 'The service could not read the request.',
      FailureKind.validation => 'Check the information you entered.',
      FailureKind.notFound => 'This item is no longer available.',
      FailureKind.payloadTooLarge => 'The request is too large.',
      FailureKind.conflict =>
        'The request conflicts with existing information.',
      FailureKind.staleRevision =>
        'This order changed. Reload it before trying again.',
      FailureKind.rateLimited => 'Too many attempts. Wait before trying again.',
      FailureKind.server => 'The service is temporarily unavailable.',
      FailureKind.invalidResponse =>
        'The service returned an unexpected response.',
      FailureKind.storage => 'Could not access the saved session.',
      FailureKind.unexpected => 'Something went wrong. Try again.',
    };
  }
}
