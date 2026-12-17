import 'dart:async';
import 'dart:typed_data';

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

typedef ImageFileResponse = ({
  Uint8List? bytes,
  String? etag,
  String? mimeType,
  bool noStore,
});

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
    Object? body,
    CancelToken? cancelToken,
    ProgressCallback? onSendProgress,
  }) => _request<T, String>(
    endpoint,
    body: body,
    cancelToken: cancelToken,
    onSendProgress: onSendProgress,
    parse: (response) => decodeApiResponse(
      endpoint.operation,
      response.statusCode!,
      response.data,
      decode,
    ),
  );

  Future<ImageFileResponse> imageFile(
    FoodSetuEndpoint endpoint, {
    String? etag,
    required int maxBytes,
    CancelToken? cancelToken,
  }) {
    if (endpoint.operation != FoodSetuOperation.imageFile || maxBytes <= 0) {
      throw const AppFailure(FailureKind.invalidRequest);
    }
    return _request<ImageFileResponse, ResponseBody>(
      endpoint,
      cancelToken: cancelToken,
      responseType: ResponseType.stream,
      headers: {
        'Accept': 'image/jpeg, image/png, application/json',
        'If-None-Match': ?etag,
      },
      parse: (response) async {
        final status = response.statusCode!;
        final stream = response.data?.stream;
        final returnedTag = response.headers.value('etag');
        final mime = response.headers
            .value('content-type')
            ?.split(';')
            .first
            .trim();
        final noStore =
            response.headers
                .value('cache-control')
                ?.split(',')
                .any((entry) => entry.trim().toLowerCase() == 'no-store') ??
            false;
        if (status == 304 && etag != null) {
          await stream?.listen(null).cancel();
          return (
            bytes: null,
            etag: returnedTag ?? etag,
            mimeType: null,
            noStore: noStore,
          );
        }
        if (status != 200 ||
            stream == null ||
            (mime != 'image/jpeg' && mime != 'image/png')) {
          await stream?.listen(null).cancel();
          if (status >= 400) throw AppFailure.fromHttp(status);
          throw AppFailure(FailureKind.invalidResponse, statusCode: status);
        }
        final bytes = BytesBuilder(copy: false);
        await for (final chunk in stream) {
          if (bytes.length + chunk.length > maxBytes) {
            throw const AppFailure(FailureKind.payloadTooLarge);
          }
          bytes.add(chunk);
        }
        if (bytes.isEmpty) throw const AppFailure(FailureKind.invalidResponse);
        return (
          bytes: bytes.takeBytes(),
          etag: returnedTag,
          mimeType: mime,
          noStore: noStore,
        );
      },
    );
  }

  /// A stored candidate can prove its identity only through GET /me.
  Future<T> verifyCandidate<T>({
    required AuthorizeRequest authorize,
    required T Function(Object?) decode,
    required CancelToken cancelToken,
  }) => _request<T, String>(
    FoodSetuEndpoint(FoodSetuOperation.me),
    parse: (response) => decodeApiResponse(
      FoodSetuOperation.me,
      response.statusCode!,
      response.data,
      decode,
    ),
    cancelToken: cancelToken,
    authorizeCandidate: authorize,
  );

  Future<T> _request<T, B>(
    FoodSetuEndpoint endpoint, {
    required FutureOr<T> Function(Response<B>) parse,
    Object? body,
    CancelToken? cancelToken,
    AuthorizeRequest? authorizeCandidate,
    ProgressCallback? onSendProgress,
    ResponseType? responseType,
    Map<String, Object?>? headers,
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
      final json = body is Map && body.keys.every((key) => key is String);
      if (operation.jsonBody != json ||
          operation.multipart != (body is FormData) ||
          (body != null && !operation.jsonBody && !operation.multipart)) {
        throw const AppFailure(FailureKind.invalidRequest);
      }
      if (!operation.public) {
        final authorize = operation.requiresOrderTaker
            ? _authorizeMenu
            : authorizeCandidate ?? _authorize;
        authorization = authorize?.call(cancellation.cancel);
        if (authorization == null || !authorization.isCurrent) {
          throw const AppFailure(FailureKind.unauthorized);
        }
      }

      final dio = _dio ??= _createDio(_testAdapter);
      timer?.start();
      final response = await dio.requestUri<B>(
        destination,
        data: body,
        cancelToken: cancellation,
        onSendProgress: onSendProgress,
        options: Options(
          method: operation.method,
          sendTimeout: body is FormData ? const Duration(seconds: 45) : null,
          contentType: switch (body) {
            FormData() => Headers.multipartFormDataContentType,
            Map() => Headers.jsonContentType,
            _ => null,
          },
          responseType: responseType,
          headers: headers,
          extra: {_authorizationKey: ?authorization},
        ),
      );
      if (_closed ||
          cancellation.isCancelled ||
          authorization?.isCurrent == false) {
        if (response.data case final ResponseBody stream) {
          await stream.stream.listen(null).cancel();
        }
        throw const AppFailure(FailureKind.cancelled);
      }
      final status = response.statusCode;
      if (status == null) throw const AppFailure(FailureKind.invalidResponse);
      if (status == 401) authorization?.expireSession();
      decoded = await parse(response);
      if (_closed ||
          cancellation.isCancelled ||
          (status != 401 && authorization?.isCurrent == false)) {
        throw const AppFailure(FailureKind.cancelled);
      }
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
