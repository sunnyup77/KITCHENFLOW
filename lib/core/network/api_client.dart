import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/api_config.dart';
import '../errors/app_failure.dart';
import '../logging/app_diagnostics.dart';
import 'api_envelope.dart';
import 'foodsetu_endpoint.dart';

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
    FailureReporter reportFailure = reportApiFailure,
  }) : this._(config, authorize, reportFailure, null);

  @visibleForTesting
  ApiClient.withTestAdapter({
    required ApiConfig config,
    required AuthorizeRequest authorize,
    required HttpClientAdapter adapter,
    FailureReporter reportFailure = reportApiFailure,
  }) : this._(config, authorize, reportFailure, adapter);

  ApiClient._(
    this._config,
    this._authorize,
    this._reportFailure,
    this._testAdapter,
  );

  final ApiConfig _config;
  final AuthorizeRequest _authorize;
  final FailureReporter _reportFailure;
  final HttpClientAdapter? _testAdapter;
  Dio? _dio;
  bool _closed = false;

  Dio _createDio(HttpClientAdapter adapter) {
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
    dio.httpClientAdapter = adapter;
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
  }) async {
    final operation = endpoint.operation;
    final cancellation = cancelToken ?? CancelToken();
    AuthorizedRequest? authorization;
    final T decoded;
    try {
      if (_closed || cancellation.isCancelled) {
        throw const AppFailure(FailureKind.cancelled);
      }
      // Only isolated tests can supply transport during Phase 02.
      final adapter = _testAdapter;
      if (adapter == null) {
        throw const AppFailure(FailureKind.networkDisabled);
      }
      final destination = endpoint.resolve(_config);
      if (operation.jsonBody != (body != null)) {
        throw const AppFailure(FailureKind.invalidRequest);
      }
      if (!operation.public) {
        authorization = _authorize(cancellation.cancel);
        if (authorization == null || !authorization.isCurrent) {
          throw const AppFailure(FailureKind.unauthorized);
        }
      }

      final dio = _dio ??= _createDio(adapter);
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
    } on AppFailure catch (failure) {
      _fail(failure, operation);
    } on DioException catch (exception) {
      _fail(_normalizeTransport(exception), operation);
    } catch (_) {
      _fail(const AppFailure(FailureKind.unexpected), operation);
    } finally {
      authorization?.release();
    }
    return decoded;
  }

  Never _fail(AppFailure failure, FoodSetuOperation operation) {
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
