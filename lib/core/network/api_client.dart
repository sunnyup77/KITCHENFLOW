import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../errors/app_failure.dart';
import '../logging/app_diagnostics.dart';
import 'api_envelope.dart';
import 'foodsetu_endpoint.dart';
import 'hosted_auth.dart';

abstract interface class AuthorizedRequest {
  String get bearerToken;
  bool get isCurrent;
  void expireSession();
  void release();
}

typedef AuthorizeRequest = AuthorizedRequest? Function(void Function() cancel);

final class ApiClient {
  static const _authorizationKey = 'kitchenflow.authorization';

  ApiClient({
    required ApiConfig config,
    required AuthorizeRequest authorize,
    HostedAuth hostedAuth = HostedAuth.disabled,
    AuthorizeRequest? authorizeMenu,
    FailureReporter reportFailure = reportApiFailure,
  }) : this._(
         config,
         authorize,
         authorizeMenu,
         reportFailure,
         hostedAuth,
         null,
         null,
       );

  @visibleForTesting
  ApiClient.withTestAdapter({
    required ApiConfig config,
    required AuthorizeRequest authorize,
    required HttpClientAdapter adapter,
    Set<FoodSetuOperation>? allowedOperations,
    AuthorizeRequest? authorizeMenu,
    FailureReporter reportFailure = reportApiFailure,
  }) : this._(
         config,
         authorize,
         authorizeMenu,
         reportFailure,
         HostedAuth.disabled,
         adapter,
         allowedOperations == null ? null : Set.unmodifiable(allowedOperations),
       );

  ApiClient._(
    this._config,
    this._authorize,
    this._authorizeMenu,
    this._reportFailure,
    this._hostedAuth,
    this._testAdapter,
    this._testOperations,
  );

  final ApiConfig _config;
  final AuthorizeRequest _authorize;
  final AuthorizeRequest? _authorizeMenu;
  final FailureReporter _reportFailure;
  final HostedAuth _hostedAuth;
  final HttpClientAdapter? _testAdapter;
  final Set<FoodSetuOperation>? _testOperations;
  Dio? _dio;
  bool _closed = false;

  bool hasTransportFor(FoodSetuOperation operation) => _testAdapter != null
      ? _testOperations?.contains(operation) ?? true
      : _hostedAuth.allows(operation);

  Dio _createDio(HttpClientAdapter? adapter) {
    final dio = Dio(
      BaseOptions(
        connectTimeout: _config.connectTimeout,
        receiveTimeout: _config.receiveTimeout,
        followRedirects: false,
        maxRedirects: 0,
        responseType: ResponseType.plain,
        validateStatus: (status) => status != null,
        headers: {'Accept': Headers.jsonContentType},
      ),
    );
    if (adapter != null) dio.httpClientAdapter = adapter;
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          try {
            _config.requireApprovedDestination(options.uri);
            final authorization = options.extra.remove(_authorizationKey);
            if (authorization is AuthorizedRequest) {
              if (!authorization.isCurrent) {
                throw const AppFailure(FailureKind.cancelled);
              }
              options.headers['Authorization'] =
                  'Bearer ${authorization.bearerToken}';
            }
            handler.next(options);
          } on AppFailure catch (failure) {
            handler.reject(
              DioException(requestOptions: options, error: failure),
            );
          }
        },
      ),
    );
    return dio;
  }

  Future<T> request<T>(
    FoodSetuEndpoint endpoint, {
    required T Function(Object?) decode,
    Map<String, Object?>? body,
    CancelToken? cancelToken,
  }) =>
      _request(endpoint, decode: decode, body: body, cancelToken: cancelToken);

  /// A stored candidate can prove its identity only through GET /me.
  Future<T> verifyCandidate<T>({
    required AuthorizeRequest authorize,
    required T Function(Object?) decode,
    required CancelToken cancelToken,
  }) => _request(
    FoodSetuEndpoint(FoodSetuOperation.me),
    decode: decode,
    cancelToken: cancelToken,
    authorizeCandidate: authorize,
  );

  Future<T> _request<T>(
    FoodSetuEndpoint endpoint, {
    required T Function(Object?) decode,
    Map<String, Object?>? body,
    CancelToken? cancelToken,
    AuthorizeRequest? authorizeCandidate,
  }) async {
    final operation = endpoint.operation;
    final cancellation = cancelToken ?? CancelToken();
    final timer = _hostedAuth.allows(operation) ? Stopwatch() : null;
    AuthorizedRequest? authorization;
    final T decoded;
    try {
      if (_closed || cancellation.isCancelled) {
        throw const AppFailure(FailureKind.cancelled);
      }
      if (!hasTransportFor(operation)) {
        throw const AppFailure(FailureKind.networkDisabled);
      }
      final destination = endpoint.resolve(_config);
      if (operation.jsonBody != (body != null)) {
        throw const AppFailure(FailureKind.invalidRequest);
      }
      if (!operation.public) {
        final authorize = operation.isMenu
            ? _authorizeMenu
            : authorizeCandidate ?? _authorize;
        authorization = authorize?.call(cancellation.cancel);
        if (authorization == null || !authorization.isCurrent) {
          throw const AppFailure(FailureKind.unauthorized);
        }
      }

      final dio = _dio ??= _createDio(_testAdapter);
      timer?.start();
      final response = await dio.requestUri<String>(
        destination,
        data: body,
        cancelToken: cancellation,
        options: Options(
          method: operation.method,
          contentType: body == null ? null : Headers.jsonContentType,
          extra: {_authorizationKey: ?authorization},
        ),
      );
      if (_closed ||
          cancellation.isCancelled ||
          authorization?.isCurrent == false) {
        throw const AppFailure(FailureKind.cancelled);
      }
      final status = response.statusCode;
      if (status == null) throw const AppFailure(FailureKind.invalidResponse);
      if (status == 401) authorization?.expireSession();
      decoded = decodeApiResponse(operation, status, response.data, decode);
      if (timer != null) {
        reportHostedAuth(operation, timer, status: status);
      }
    } on AppFailure catch (failure) {
      _fail(failure, operation, timer);
    } on DioException catch (exception) {
      _fail(_normalizeTransport(exception), operation, timer);
    } catch (_) {
      _fail(const AppFailure(FailureKind.unexpected), operation, timer);
    } finally {
      authorization?.release();
    }
    return decoded;
  }

  Never _fail(
    AppFailure failure,
    FoodSetuOperation operation,
    Stopwatch? timer,
  ) {
    if (timer?.isRunning == true) {
      reportHostedAuth(
        operation,
        timer!,
        status: failure.statusCode,
        failure: failure.kind,
      );
    }
    if (failure.kind != FailureKind.cancelled) {
      _reportFailure(failure, operation);
    }
    throw failure;
  }

  void close() {
    if (_closed) return;
    _closed = true;
    final dio = _dio;
    if (dio != null) {
      dio.close(force: true);
    } else {
      _testAdapter?.close(force: true);
    }
  }
}

AppFailure _normalizeTransport(DioException exception) {
  if (exception.error case final AppFailure failure) return failure;
  return AppFailure(switch (exception.type) {
    DioExceptionType.connectionTimeout => FailureKind.connectionTimeout,
    DioExceptionType.receiveTimeout ||
    DioExceptionType.transformTimeout => FailureKind.receiveTimeout,
    DioExceptionType.sendTimeout => FailureKind.sendTimeout,
    DioExceptionType.cancel => FailureKind.cancelled,
    DioExceptionType.connectionError ||
    DioExceptionType.badCertificate => FailureKind.transport,
    DioExceptionType.badResponse => FailureKind.invalidResponse,
    DioExceptionType.unknown => FailureKind.unexpected,
  });
}
