import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../core/session/session_controller.dart';
import 'auth_api.dart';

enum AuthAction {
  restore('Verifying your session…'),
  login('Signing you in…'),
  register('Creating your account…'),
  logout('Signing you out…');

  const AuthAction(this.loadingMessage);

  final String loadingMessage;
}

enum AuthNotice { registered, signedOut, localSignOut }

final class AuthViewState {
  const AuthViewState({
    this.action,
    this.busy = false,
    this.failure,
    this.notice,
    this.loadingMessage,
  });

  final AuthAction? action;
  final bool busy;
  final AppFailure? failure;
  final AuthNotice? notice;
  final String? loadingMessage;

  bool isBusy(AuthAction action) => busy && this.action == action;

  String? errorFor(AuthAction action) {
    final error = failure;
    if (error == null || this.action != action) return null;
    if (action == AuthAction.login && error.kind == FailureKind.unauthorized) {
      return 'The mobile number or password is incorrect.';
    }
    if (action == AuthAction.register) {
      if (error.kind == FailureKind.conflict) {
        return 'An account already uses this mobile number.';
      }
      if (error.code == FoodSetuErrorCode.forbidden) {
        return 'The invitation code was rejected for this role.';
      }
    }
    return error.userMessage;
  }
}

final authControllerProvider = NotifierProvider<AuthController, AuthViewState>(
  AuthController.new,
);

final class AuthController extends Notifier<AuthViewState> {
  CancelToken? _pending;
  bool _disposed = false;

  SessionController get _session =>
      ref.read(productionSessionProvider.notifier);

  AuthApi get _api => ref.read(authApiProvider);

  @override
  AuthViewState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _pending?.cancel();
      _pending = null;
    });
    return const AuthViewState();
  }

  Future<void> restore() => _execute(AuthAction.restore, (request) async {
    if (ref.read(sessionStoreProvider) == null) return null;
    final candidate = await _session.readCandidate();
    if (!_isCurrent(request) || candidate == null) {
      if (_isCurrent(request)) _requireCleanStorage();
      return null;
    }

    try {
      final identity = await _api.verify(
        (cancel) => _session.authorizeCandidate(candidate, cancel),
        request,
      );
      if (!_isCurrent(request)) return null;
      await _session.acceptVerified(
        verificationGeneration: candidate.generation,
        accountId: identity.id,
        role: identity.role,
        displayName: identity.displayName,
        mobileNumber: identity.mobileNumber,
        credential: candidate.credential,
      );
      if (_isCurrent(request)) _requireCleanStorage();
    } on AppFailure catch (failure) {
      if (!_isCurrent(request)) return null;
      if (failure.kind == FailureKind.unauthorized ||
          !candidate.credential.expiresAt.isAfter(
            ref.read(sessionClockProvider)(),
          )) {
        await _session.rejectCandidate(candidate);
        if (_isCurrent(request)) _requireCleanStorage();
      } else {
        _session.verificationUnavailable(candidate.generation, failure);
        rethrow;
      }
    }
    return null;
  });

  Future<void> signIn(SignInDetails details) =>
      _execute(AuthAction.login, (request) async {
        if (!_api.isAvailable) {
          throw const AppFailure(FailureKind.networkDisabled);
        }
        if (ref.read(sessionStoreProvider) == null) {
          throw const AppFailure(FailureKind.storage);
        }
        final generation = _session.beginVerification();
        try {
          final result = await _api.login(
            details,
            ref.read(sessionClockProvider)(),
            request,
          );
          if (!_isCurrent(request)) return null;
          await _session.acceptVerified(
            verificationGeneration: generation,
            accountId: result.identity.id,
            role: result.identity.role,
            displayName: result.identity.displayName,
            mobileNumber: result.identity.mobileNumber,
            credential: result.credential,
          );
          if (!_isCurrent(request)) return null;
          _requireCleanStorage();
          if (!ref.read(productionSessionProvider).isVerified) {
            throw const AppFailure(FailureKind.unauthorized);
          }
        } on AppFailure {
          if (_isCurrent(request)) _session.cancelVerification();
          rethrow;
        }
        return null;
      });

  Future<void> register(RegistrationDetails details) =>
      _execute(AuthAction.register, (request) async {
        await _api.register(details, request);
        return AuthNotice.registered;
      });

  Future<void> signOut() => _execute(AuthAction.logout, (request) async {
    try {
      await _api.logout(request);
    } on AppFailure catch (failure) {
      if (failure.kind != FailureKind.unauthorized) rethrow;
    }
    if (!_isCurrent(request)) return null;
    await _session.signOut();
    if (_isCurrent(request)) _requireCleanStorage();
    return AuthNotice.signedOut;
  });

  Future<void> signOutOnDevice({required AuthAction from}) =>
      _execute(from, (request) async {
        await _session.signOut();
        if (_isCurrent(request)) _requireCleanStorage();
        return AuthNotice.localSignOut;
      }, loadingMessage: AuthAction.logout.loadingMessage);

  void Function() formCancellation(AuthAction action) {
    final request = _pending;
    return () {
      if (request == null || !_isCurrent(request) || !state.isBusy(action)) {
        return;
      }
      request.cancel();
      _pending = null;
      if (action == AuthAction.login) _session.cancelVerification();
      state = const AuthViewState();
    };
  }

  void _requireCleanStorage() {
    final failure = ref.read(productionSessionProvider).failure;
    if (failure?.kind == FailureKind.storage) throw failure!;
  }

  bool _owns(CancelToken request) => !_disposed && identical(_pending, request);

  bool _isCurrent(CancelToken request) =>
      _owns(request) && !request.isCancelled;

  Future<void> _execute(
    AuthAction action,
    Future<AuthNotice?> Function(CancelToken) operation, {
    String? loadingMessage,
  }) async {
    if (_pending != null) return;
    final request = _pending = CancelToken();
    state = AuthViewState(
      action: action,
      busy: true,
      loadingMessage: loadingMessage ?? action.loadingMessage,
    );
    try {
      final notice = await operation(request);
      if (_owns(request)) {
        state = AuthViewState(notice: request.isCancelled ? null : notice);
      }
    } on AppFailure catch (failure) {
      if (_owns(request)) {
        state = request.isCancelled || failure.kind == FailureKind.cancelled
            ? const AuthViewState()
            : AuthViewState(action: action, failure: failure);
      }
    } catch (_) {
      if (_isCurrent(request)) {
        state = AuthViewState(
          action: action,
          failure: const AppFailure(FailureKind.unexpected),
        );
      }
    } finally {
      if (identical(_pending, request)) _pending = null;
    }
  }
}
