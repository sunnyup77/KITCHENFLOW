import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/errors/app_failure.dart';
import 'package:kitchenflow/core/network/api_client.dart';
import 'package:kitchenflow/core/network/api_client_provider.dart';
import 'package:kitchenflow/core/session/session_controller.dart';
import 'package:kitchenflow/core/session/session_state.dart';
import 'package:kitchenflow/core/session/session_store.dart';
import 'package:kitchenflow/features/auth/auth_controller.dart';

import 'fake_session_store.dart';
import 'fake_transport.dart';

const loginDetails = (mobile: '9000000000', password: ' fixture password ');
const registration = (
  name: '  Test Staff  ',
  mobile: '9000000000',
  password: ' fixture password ',
  role: StaffRole.chef,
  inviteCode: '  fixture invitation  ',
);

Map<String, Object> identity(
  StaffRole role, {
  int id = 7,
  String name = 'Test Staff',
  String mobile = '9000000000',
}) => {'id': id, 'name': name, 'mobile': mobile, 'role': role.wireName};

ResponseBody loginResponse(StaffRole role, String marker, {int id = 7}) =>
    success({
      'token': marker * 64,
      'expires_in': 43200,
      'user': {...identity(role, id: id), 'created_at': '2026-12-01T12:00:00Z'},
    });

void main() {
  final now = DateTime.utc(2026, 12, 14, 7);
  late TestStore store;
  late FakeTransport transport;
  late ProviderContainer container;

  void start(FutureOr<ResponseBody> Function(RequestOptions) respond) {
    transport = FakeTransport(respond);
    container = ProviderContainer.test(
      overrides: [
        sessionStoreProvider.overrideWithValue(store),
        sessionClockProvider.overrideWithValue(() => now),
        apiClientProvider.overrideWith((ref) {
          final api = ApiClient.withTestAdapter(
            config: ref.read(apiConfigProvider),
            authorize: ref.read(productionSessionProvider.notifier).authorize,
            adapter: transport,
            reportFailure: (_, _) {},
          );
          ref.onDispose(api.close);
          return api;
        }),
      ],
    );
  }

  AuthController auth() => container.read(authControllerProvider.notifier);
  AuthViewState view() => container.read(authControllerProvider);
  SessionState session() => container.read(productionSessionProvider);
  SessionCredential candidate({bool expired = false}) => SessionCredential(
    token: 'b' * 64,
    expiresAt: now.add(Duration(seconds: expired ? 0 : 600)),
  );

  setUp(() => store = TestStore());

  test('registration sends the exact wire fields and leaves the session signed out', () async {
    start((_) => success(identity(StaffRole.chef), status: 201));
    await auth().register(registration);

    final request = transport.requests.single;
    expect(request.method, 'POST');
    expect(request.uri.path, '/api/v1/register');
    expect(request.headers['Authorization'], isNull);
    expect(jsonDecode(transport.requestBodies.single!), {
      'name': 'Test Staff',
      'mobile': registration.mobile,
      'password': registration.password,
      'role': 'CHEF',
      'invite_code': 'fixture invitation',
    });
    expect(view().notice, AuthNotice.registered);
    expect(session().status, SessionStatus.signedOut);
    expect(store.saved, isNull);
  });

  for (final (status, code, kind) in [
    (403, 'FORBIDDEN', FailureKind.forbidden),
    (409, 'CONFLICT', FailureKind.conflict),
    (422, 'VALIDATION_ERROR', FailureKind.validation),
    (429, 'RATE_LIMITED', FailureKind.rateLimited),
  ]) {
    test('registration maps $status without retrying', () async {
      start((_) => backendError(status, code));
      await auth().register(registration);
      expect(view().failure?.kind, kind);
      expect(view().errorFor(AuthAction.register), isNotNull);
      expect(view().busy, isFalse);
      expect(transport.requests, hasLength(1));
      expect(store.saved, isNull);
    });
  }

  test(
    'login trusts the server role, stores expiry and uses bearer-only logout',
    () async {
      start(
        (request) => request.uri.path.endsWith('/login')
            ? loginResponse(StaffRole.chef, 'a')
            : success(null),
      );
      await auth().signIn(loginDetails);
      final login = transport.requests.single;
      expect(login.method, 'POST');
      expect(login.uri.path, '/api/v1/login');
      expect(login.headers['Authorization'], isNull);
      expect(jsonDecode(transport.requestBodies.single!), {
        'mobile': loginDetails.mobile,
        'password': loginDetails.password,
      });
      expect(session().role, StaffRole.chef);
      expect(session().accountId, 7);
      expect(store.saved?.token, 'a' * 64);
      expect(store.saved?.expiresAt, now.add(const Duration(hours: 12)));

      await auth().signOut();
      final logout = transport.requests.last;
      expect(logout.method, 'POST');
      expect(logout.uri.path, '/api/v1/logout');
      expect(logout.headers['Authorization'], 'Bearer ${'a' * 64}');
      expect(logout.data, isNull);
      expect(transport.requestBodies.last, isNull);
      expect(store.saved, isNull);
      expect(session().role, isNull);
    },
  );

  test(
    'a 401 from login is invalid credentials; a timeout is recoverable',
    () async {
      var timeout = false;
      start((request) {
        if (timeout) {
          throw DioException(
            requestOptions: request,
            type: DioExceptionType.receiveTimeout,
          );
        }
        return backendError(401, 'UNAUTHENTICATED');
      });
      await auth().signIn(loginDetails);
      expect(
        view().errorFor(AuthAction.login),
        'The mobile number or password is incorrect.',
      );
      expect(session().status, SessionStatus.signedOut);
      timeout = true;
      await auth().signIn(loginDetails);
      expect(view().failure?.kind, FailureKind.receiveTimeout);
      expect(view().busy, isFalse);
      expect(transport.requests, hasLength(2));
      expect(store.saved, isNull);
    },
  );

  test(
    'restoration holds protected access until /me returns the current role',
    () async {
      store.saved = candidate();
      final pending = Completer<ResponseBody>();
      final began = Completer<void>();
      start((_) {
        began.complete();
        return pending.future;
      });
      final restoration = auth().restore();
      await began.future;
      expect(view().isBusy(AuthAction.restore), isTrue);
      expect(session().status, SessionStatus.unverified);
      expect(
        container.read(productionSessionProvider.notifier).authorize(() {}),
        isNull,
      );
      final verify = transport.requests.single;
      expect(verify.uri.path, '/api/v1/me');
      expect(verify.method, 'GET');
      expect(verify.headers['Authorization'], 'Bearer ${'b' * 64}');
      expect(verify.data, isNull);
      pending.complete(success(identity(StaffRole.orderTaker)));
      await restoration;
      expect(session().role, StaffRole.orderTaker);
      expect(view().busy, isFalse);
    },
  );

  test(
    'an expired local credential is deleted without making a request',
    () async {
      store.saved = candidate(expired: true);
      start((_) => throw StateError('Unexpected request'));
      await auth().restore();
      expect(transport.requests, isEmpty);
      expect(session().status, SessionStatus.expired);
      expect(store.saved, isNull);
    },
  );

  test(
    'a restore timeout preserves the candidate; a later 401 deletes it',
    () async {
      store.saved = candidate();
      var unauthorized = false;
      start((request) {
        if (unauthorized) return backendError(401, 'UNAUTHENTICATED');
        throw DioException(
          requestOptions: request,
          type: DioExceptionType.connectionTimeout,
        );
      });
      await auth().restore();
      expect(view().failure?.kind, FailureKind.connectionTimeout);
      expect(session().status, SessionStatus.verificationUnavailable);
      expect(store.saved, isNotNull);
      expect(transport.requests, hasLength(1));
      unauthorized = true;
      await auth().restore();
      expect(session().status, SessionStatus.expired);
      expect(store.saved, isNull);
      expect(view().failure, isNull);
    },
  );

  test('logout rejects duplicate attempts and offers local cleanup if revocation is unconfirmed', () async {
    final failedLogout = Completer<ResponseBody>();
    start(
      (request) => request.uri.path.endsWith('/login')
          ? loginResponse(StaffRole.chef, 'a')
          : failedLogout.future,
    );
    await auth().signIn(loginDetails);
    final logout = auth().signOut();
    await auth().signOut();
    failedLogout.complete(backendError(500, 'SERVER_ERROR'));
    await logout;
    expect(transport.requests, hasLength(2));
    expect(view().failure?.kind, FailureKind.server);
    expect(store.saved, isNotNull);
    await auth().signOutOnDevice(from: AuthAction.logout);
    expect(view().notice, AuthNotice.localSignOut);
    expect(store.saved, isNull);
    expect(session().status, SessionStatus.signedOut);
  });

  test(
    'a cancelled login cannot install its role or token over a newer account',
    () async {
      final oldAttempt = Completer<ResponseBody>();
      final started = Completer<void>();
      start((_) {
        if (transport.requests.length > 1) {
          return loginResponse(StaffRole.orderTaker, 'c', id: 20);
        }
        started.complete();
        return oldAttempt.future;
      });
      final oldLogin = auth().signIn(loginDetails);
      await started.future;
      await auth().signIn(loginDetails);
      expect(transport.requests, hasLength(1));
      auth().formCancellation(AuthAction.login)();
      await auth().signIn((mobile: '8000000000', password: 'other fixture'));
      oldAttempt.complete(loginResponse(StaffRole.chef, 'a'));
      await oldLogin;
      expect(session().role, StaffRole.orderTaker);
      expect(session().accountId, 20);
      expect(store.saved?.token, 'c' * 64);
    },
  );

  test('failed persistence leaves protected state closed', () async {
    store.failWrite = true;
    start((_) => loginResponse(StaffRole.chef, 'a'));
    await auth().signIn(loginDetails);
    expect(view().failure?.kind, FailureKind.storage);
    expect(store.saved, isNull);
    expect(session().isVerified, isFalse);
  });

  test(
    'session cancellation during a pending logout dismisses loading',
    () async {
      final started = Completer<void>();
      final pending = Completer<ResponseBody>();
      start((request) {
        if (request.uri.path.endsWith('/login')) {
          return loginResponse(StaffRole.chef, 'a');
        }
        started.complete();
        return pending.future;
      });
      await auth().signIn(loginDetails);
      final logout = auth().signOut();
      await started.future;
      await container.read(productionSessionProvider.notifier).signOut();
      await logout;
      pending.complete(success(null));
      expect(view().busy, isFalse);
      expect(session().isVerified, isFalse);
      expect(store.saved, isNull);
    },
  );

  test(
    'an unauthorized logout clears local credentials without a retry',
    () async {
      start(
        (request) => request.uri.path.endsWith('/login')
            ? loginResponse(StaffRole.chef, 'a')
            : backendError(401, 'UNAUTHENTICATED'),
      );
      await auth().signIn(loginDetails);
      await auth().signOut();
      expect(transport.requests, hasLength(2));
      expect(view().notice, AuthNotice.signedOut);
      expect(session().status, SessionStatus.signedOut);
      expect(store.saved, isNull);
    },
  );
}
