import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/config/api_config.dart';
import 'package:kitchenflow/core/errors/app_failure.dart';
import 'package:kitchenflow/core/network/api_client.dart';
import 'package:kitchenflow/core/network/foodsetu_endpoint.dart';

import 'fake_transport.dart';

Matcher failure(FailureKind kind) =>
    isA<AppFailure>().having((error) => error.kind, 'kind', kind);

class TestAuthorization implements AuthorizedRequest {
  int expired = 0;
  bool released = false;

  @override
  final bearerToken = 'synthetic-test-bearer';
  @override
  bool get isCurrent => expired == 0;

  @override
  void expireSession() => expired++;

  @override
  void release() => released = true;
}

void main() {
  test('endpoint registry matches the original OpenAPI operations', () {
    final spec = jsonDecode(
      File('docs/api/openapi.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final paths = spec['paths'] as Map<String, dynamic>;
    final methods = <String>{};
    for (final operation in FoodSetuOperation.values.where(
      (op) => !op.isImage,
    )) {
      final method = operation.method.toLowerCase();
      final path = '/${operation.path}';
      final definition = paths[path][method] as Map<String, dynamic>;
      final responses = definition['responses'] as Map<String, dynamic>;
      final codes = responses.keys.map(int.parse).where((code) => code < 300);
      expect(operation.successCodes, unorderedEquals(codes));
      expect(operation.public, (definition['security'] as List).isEmpty);
      expect(operation.jsonBody, definition.containsKey('requestBody'));
      methods.add('$method $path');
    }
    expect(
      methods,
      unorderedEquals(
        paths.entries.expand(
          (path) =>
              (path.value as Map).keys.map((method) => '$method ${path.key}'),
        ),
      ),
    );
  });

  test('approved origin and endpoint parameters are constrained', () {
    final config = ApiConfig();
    String uri(String suffix) => '${ApiConfig.foodSetuBase}$suffix';
    expect(
      FoodSetuEndpoint(
        FoodSetuOperation.orderDetails,
        id: 4294967295,
      ).resolve(config).toString(),
      uri('orders/4294967295'),
    );
    expect(
      FoodSetuEndpoint(
        FoodSetuOperation.listOrders,
        status: OrderFilter.ready,
        page: 2,
      ).resolve(config).queryParameters,
      {'status': 'READY', 'page': '2'},
    );
    expect(
      () => FoodSetuEndpoint(FoodSetuOperation.listOrders, page: 100001),
      throwsArgumentError,
    );
    expect(
      () => FoodSetuEndpoint(FoodSetuOperation.orderDetails, id: 4294967296),
      throwsArgumentError,
    );
    expect(
      () => FoodSetuEndpoint(FoodSetuOperation.me, id: 1),
      throwsArgumentError,
    );
    expect(
      () => FoodSetuEndpoint(FoodSetuOperation.me, status: OrderFilter.ready),
      throwsArgumentError,
    );
    final base = ApiConfig.foodSetuBase;
    for (final forbidden in [
      base.replace(scheme: 'http'),
      base.replace(port: 444),
      base.replace(userInfo: 'user'),
      base.replace(path: '/api/v10/'),
      base.replace(fragment: 'fragment'),
      base.replace(host: 'example.invalid'),
    ]) {
      expect(
        () => ApiConfig(baseUri: forbidden),
        throwsA(failure(FailureKind.invalidDestination)),
      );
    }
    expect(
      () => config.requireApprovedDestination(Uri.parse(uri('%2Fme'))),
      throwsA(failure(FailureKind.invalidDestination)),
    );
  });

  test('application client blocks networking before authorization', () async {
    final api = ApiClient(
      config: ApiConfig(),
      authorize: (_) => throw StateError('Unexpected authorization'),
    );
    addTearDown(api.close);
    await expectLater(
      api.request(
        FoodSetuEndpoint(FoodSetuOperation.me),
        decode: (data) => data,
      ),
      throwsA(failure(FailureKind.networkDisabled)),
    );
  });

  test('adds only contract headers and uses exact methods and paths', () async {
    final lease = TestAuthorization();
    final transport = FakeTransport(
      (options) => options.uri.path.endsWith('/logout')
          ? success(null)
          : success({'id': 1}),
    );
    final api = ApiClient.withTestAdapter(
      config: ApiConfig(),
      authorize: (_) => lease,
      adapter: transport,
    );
    addTearDown(api.close);
    expect(
      await api.request(
        FoodSetuEndpoint(FoodSetuOperation.login),
        body: {'mobile': 'fictional'},
        decode: (data) => (data as Map)['id'],
      ),
      1,
    );
    await api.request(
      FoodSetuEndpoint(FoodSetuOperation.logout),
      decode: (data) => data,
    );
    final [login, logout] = transport.requests;
    expect(login.method, 'POST');
    expect(login.uri.path, '/api/v1/login');
    expect(login.headers['Authorization'], isNull);
    expect(login.headers['Accept'], 'application/json');
    expect(login.contentType, 'application/json');
    expect(logout.headers['Authorization'], 'Bearer ${lease.bearerToken}');
    expect(logout.contentType, isNull);
    expect(logout.followRedirects, isFalse);
    expect(logout.maxRedirects, 0);
    expect(logout.connectTimeout, const Duration(seconds: 10));
    expect(logout.receiveTimeout, const Duration(seconds: 30));
    expect(lease.released, isTrue);
    api.close();
    expect(transport.closed, isTrue);
  });

  test('rejects missing session and wrong body without dispatching', () async {
    final transport = FakeTransport(
      (_) => throw StateError('Unexpected dispatch'),
    );
    final api = ApiClient.withTestAdapter(
      config: ApiConfig(),
      authorize: (_) => null,
      adapter: transport,
    );
    addTearDown(api.close);
    await expectLater(
      api.request(
        FoodSetuEndpoint(FoodSetuOperation.me),
        decode: (data) => data,
      ),
      throwsA(failure(FailureKind.unauthorized)),
    );
    await expectLater(
      api.request(
        FoodSetuEndpoint(FoodSetuOperation.login),
        decode: (data) => data,
      ),
      throwsA(failure(FailureKind.invalidRequest)),
    );
    expect(transport.requests, isEmpty);
  });

  test(
    'handles order creation and replay statuses and nullable logout',
    () async {
      for (final status in [200, 201]) {
        final api = ApiClient.withTestAdapter(
          config: ApiConfig(),
          authorize: (_) => TestAuthorization(),
          authorizeMenu: (_) => TestAuthorization(),
          adapter: FakeTransport((_) => success({'id': 1}, status: status)),
        );
        addTearDown(api.close);
        expect(
          await api.request(
            FoodSetuEndpoint(FoodSetuOperation.createOrder),
            body: {'client_order_id': 'fixture'},
            decode: (data) => (data as Map)['id'],
          ),
          1,
        );
      }
    },
  );

  final errors = [
    (400, 'INVALID_JSON', FailureKind.invalidRequest),
    (401, 'UNAUTHENTICATED', FailureKind.unauthorized),
    (403, 'FORBIDDEN', FailureKind.forbidden),
    (403, 'HTTPS_REQUIRED', FailureKind.forbidden),
    (403, 'TRANSITION_FORBIDDEN', FailureKind.forbidden),
    (404, 'NOT_FOUND', FailureKind.notFound),
    (409, 'CONFLICT', FailureKind.conflict),
    (409, 'STALE_REVISION', FailureKind.staleRevision),
    (413, 'PAYLOAD_TOO_LARGE', FailureKind.payloadTooLarge),
    (422, 'VALIDATION_ERROR', FailureKind.validation),
    (429, 'RATE_LIMITED', FailureKind.rateLimited),
    (500, 'SERVER_ERROR', FailureKind.server),
  ];
  for (final (status, code, kind) in errors) {
    test('maps $status $code and sends a mutation once', () async {
      final lease = TestAuthorization();
      final transport = FakeTransport((_) => backendError(status, code));
      final reported = <AppFailure>[];
      final api = ApiClient.withTestAdapter(
        config: ApiConfig(),
        authorize: (_) => lease,
        authorizeMenu: (_) => lease,
        adapter: transport,
        reportFailure: (failure, _) => reported.add(failure),
      );
      addTearDown(api.close);
      await expectLater(
        api.request(
          FoodSetuEndpoint(FoodSetuOperation.createOrder),
          body: {},
          decode: (data) => data,
        ),
        throwsA(failure(kind)),
      );
      expect(transport.requests, hasLength(1));
      expect(lease.expired, status == 401 ? 1 : 0);
      expect(reported.single.code?.wireName, code);
      expect(
        reported.single.userMessage,
        isNot(contains('Fixture private message')),
      );
    });
  }

  test('public login failure never touches the session', () async {
    final api = ApiClient.withTestAdapter(
      config: ApiConfig(),
      authorize: (_) => throw StateError('Unexpected authorization'),
      adapter: FakeTransport((_) => backendError(401, 'UNAUTHENTICATED')),
    );
    addTearDown(api.close);
    await expectLater(
      api.request(
        FoodSetuEndpoint(FoodSetuOperation.login),
        body: {},
        decode: (data) => data,
      ),
      throwsA(failure(FailureKind.unauthorized)),
    );
  });

  test('rejects malformed envelopes, incorrect codes and invalid data', () async {
    for (final (body, status) in [
      ('not-json', 200),
      ('{}', 200),
      ('{"success":true,"message":"ok","data":null,"error_code":null}', 200),
      ('{"success":"true","message":"ok","data":{},"error_code":null}', 200),
      (
        '{"success":false,"message":"no","data":null,"error_code":"FORBIDDEN"}',
        200,
      ),
      (
        '{"success":true,"message":"ok","data":{},"error_code":"FORBIDDEN"}',
        200,
      ),
      ('{"success":true,"message":"ok","data":[],"error_code":null}', 200),
      ('{"success":true,"message":"ok","data":{},"error_code":null}', 302),
    ]) {
      final api = ApiClient.withTestAdapter(
        config: ApiConfig(),
        authorize: (_) => TestAuthorization(),
        adapter: FakeTransport((_) => ResponseBody.fromString(body, status)),
      );
      addTearDown(api.close);
      await expectLater(
        api.request(
          FoodSetuEndpoint(FoodSetuOperation.me),
          decode: (data) => data as Map<String, Object?>,
        ),
        throwsA(failure(FailureKind.invalidResponse)),
      );
    }
  });

  for (final (type, kind) in [
    (DioExceptionType.connectionTimeout, FailureKind.connectionTimeout),
    (DioExceptionType.receiveTimeout, FailureKind.receiveTimeout),
    (DioExceptionType.connectionError, FailureKind.transport),
    (DioExceptionType.badCertificate, FailureKind.transport),
  ]) {
    test('maps $type without inferring that the device is offline', () async {
      final api = ApiClient.withTestAdapter(
        config: ApiConfig(),
        authorize: (_) => TestAuthorization(),
        adapter: FakeTransport(
          (request) => throw DioException(
            requestOptions: request,
            type: type,
            message: 'private diagnostic',
          ),
        ),
      );
      addTearDown(api.close);
      await expectLater(
        api.request(
          FoodSetuEndpoint(FoodSetuOperation.me),
          decode: (data) => data,
        ),
        throwsA(failure(kind)),
      );
    });
  }

  test(
    'cancels an in-flight call without reporting an error to the UI',
    () async {
      final started = Completer<void>();
      final response = Completer<ResponseBody>();
      final cancellation = CancelToken();
      final transport = FakeTransport((_) {
        started.complete();
        return response.future;
      });
      final api = ApiClient.withTestAdapter(
        config: ApiConfig(),
        authorize: (_) => TestAuthorization(),
        adapter: transport,
        reportFailure: (_, _) => fail('Cancellation must not be reported'),
      );
      addTearDown(api.close);
      final pending = api.request(
        FoodSetuEndpoint(FoodSetuOperation.me),
        decode: (data) => data,
        cancelToken: cancellation,
      );
      final assertion = expectLater(
        pending,
        throwsA(failure(FailureKind.cancelled)),
      );
      await started.future;
      cancellation.cancel();
      response.complete(success({'id': 1}));
      await assertion;
    },
  );
}
