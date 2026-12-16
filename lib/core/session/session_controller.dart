import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/app_failure.dart';
import '../logging/app_diagnostics.dart';
import '../network/api_client.dart';
import 'android_session_store.dart';
import 'session_state.dart';
import 'session_store.dart';

final sessionStoreProvider = Provider<SessionStore?>(
  (ref) => !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? const AndroidSessionStore()
      : null,
);
final sessionClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);
final productionSessionProvider =
    NotifierProvider<SessionController, SessionState>(SessionController.new);

final class SessionCandidate {
  const SessionCandidate(this.generation, this.credential);

  final int generation;
  final SessionCredential credential;
}

final class SessionController extends Notifier<SessionState> {
  final _pending = <Object, void Function()>{};
  Future<void> _storageTail = Future<void>.value();
  SessionCredential? _credential;
  SessionCandidate? _restoring;
  Timer? _expiry;
  int _generation = 0;
  bool _cleanupRequired = false;
  bool _disposed = false;

  @override
  SessionState build() {
    _disposed = false;
    ref.onDispose(() {
      _disposed = true;
      _generation++;
      _clearInMemory();
    });
    return SessionState(
      status: SessionStatus.signedOut,
      generation: _generation,
    );
  }

  int beginVerification() => _advance(SessionStatus.unverified);

  Future<SessionCandidate?> readCandidate() async {
    if (_cleanupRequired) throw const AppFailure(FailureKind.storage);
    final generation = beginVerification();
    try {
      final storage = captureStartupTimings ? (Stopwatch()..start()) : null;
      final candidate = await _withStorage((store) => store.read());
      if (storage != null) reportStartupTiming('secure_storage_read', storage);
      if (!_isCurrent(generation)) return null;
      if (_cleanupRequired) throw const AppFailure(FailureKind.storage);
      if (candidate == null) {
        _advance(SessionStatus.signedOut);
        return null;
      }
      if (!candidate.hasValidToken || _hasExpired(candidate)) {
        await _endSession(SessionStatus.expired);
        return null;
      }
      return _restoring = SessionCandidate(generation, candidate);
    } on AppFailure catch (error) {
      verificationUnavailable(generation, error);
      rethrow;
    }
  }

  Future<void> acceptVerified({
    required int verificationGeneration,
    required int accountId,
    required SessionCredential credential,
    StaffRole? role,
    String? displayName,
    String? mobileNumber,
  }) async {
    if (!_isCurrent(verificationGeneration) ||
        state.status != SessionStatus.unverified) {
      return;
    }
    if (accountId < 1 || !credential.hasValidToken) {
      throw const AppFailure(FailureKind.invalidResponse);
    }
    if (_hasExpired(credential)) {
      await _endSession(SessionStatus.expired);
      return;
    }

    // Claim this verification before awaiting storage so a concurrent result
    // from the same verification cannot install a second identity.
    final generation = _advance(SessionStatus.unverified);
    try {
      await _withStorage((store) async {
        if (!_isCurrent(generation)) return;
        try {
          await store.write(credential);
        } catch (_) {
          _cleanupRequired = true;
          await store.delete();
          _cleanupRequired = false;
          rethrow;
        }
        if (!_isCurrent(generation)) {
          // No newer write can start until this obsolete write is removed.
          try {
            await store.delete();
          } catch (_) {
            _cleanupRequired = true;
            rethrow;
          }
        }
      });
    } on AppFailure catch (error) {
      verificationUnavailable(generation, error);
      rethrow;
    }
    if (!_isCurrent(generation)) return;
    _cleanupRequired = false;
    if (_hasExpired(credential)) {
      await _endSession(SessionStatus.expired);
      return;
    }
    _credential = credential;
    _expiry = Timer(credential.expiresAt.difference(_now()), () {
      _expire(generation);
    });
    state = SessionState(
      status: SessionStatus.verified,
      generation: generation,
      accountId: accountId,
      role: role,
      displayName: displayName,
      mobileNumber: mobileNumber,
    );
  }

  void verificationUnavailable(int generation, AppFailure failure) {
    if (!_isCurrent(generation) || state.status != SessionStatus.unverified) {
      return;
    }
    state = SessionState(
      status: SessionStatus.verificationUnavailable,
      generation: generation,
      failure: failure,
    );
  }

  AuthorizedRequest? authorizeOrderTaker(void Function() cancel) =>
      state.role == StaffRole.orderTaker ? authorize(cancel) : null;

  AuthorizedRequest? authorize(void Function() cancel) {
    final generation = state.generation;
    if (!_canUse(generation)) return null;
    final request = Object();
    _pending[request] = cancel;
    return _SessionRequest(
      _credential!.token,
      () => _canUse(generation),
      () => _expire(generation, endingRequest: request),
      () => _pending.remove(request),
    );
  }

  /// Only the API client's candidate verification request may use this grant.
  AuthorizedRequest? authorizeCandidate(
    SessionCandidate candidate,
    void Function() cancel,
  ) {
    bool canVerify() =>
        identical(_restoring, candidate) &&
        _isCurrent(candidate.generation) &&
        state.status == SessionStatus.unverified &&
        !_hasExpired(candidate.credential);
    if (!canVerify()) return null;

    final request = Object();
    _pending[request] = cancel;
    return _SessionRequest(
      candidate.credential.token,
      canVerify,
      () {}, // The caller awaits cleanup after a 401.
      () => _pending.remove(request),
    );
  }

  Future<void> rejectCandidate(SessionCandidate candidate) async {
    if (identical(_restoring, candidate) && _isCurrent(candidate.generation)) {
      await _endSession(SessionStatus.expired);
    }
  }

  void cancelVerification() {
    if (state.status == SessionStatus.unverified) {
      _advance(SessionStatus.signedOut);
    }
  }

  Future<void> signOut() => _endSession(SessionStatus.signedOut);

  bool _isCurrent(int generation) =>
      !_disposed && state.generation == generation;

  bool _canUse(int generation) {
    if (!_isCurrent(generation) || !state.isVerified) return false;
    final credential = _credential;
    if (credential == null) return false;
    if (!_hasExpired(credential)) return true;
    _expire(generation);
    return false;
  }

  DateTime _now() => ref.read(sessionClockProvider)();

  bool _hasExpired(SessionCredential credential) =>
      !credential.expiresAt.isAfter(_now());

  void _expire(int generation, {Object? endingRequest}) {
    if (!_isCurrent(generation) || !state.isVerified) return;
    _pending.remove(endingRequest);
    unawaited(_endSession(SessionStatus.expired));
  }

  Future<void> _endSession(SessionStatus status) async {
    _cleanupRequired = true;
    final generation = _advance(status);
    try {
      await _withStorage((store) => store.delete());
      if (_isCurrent(generation)) _cleanupRequired = false;
    } on AppFailure catch (failure) {
      if (_isCurrent(generation)) {
        state = SessionState(
          status: status,
          generation: generation,
          failure: failure,
        );
      }
    }
  }

  int _advance(SessionStatus status) {
    final generation = ++_generation;
    _clearInMemory();
    state = SessionState(status: status, generation: generation);
    return generation;
  }

  void _clearInMemory() {
    _expiry?.cancel();
    _expiry = null;
    _credential = null;
    _restoring = null;
    final cancellations = _pending.values.toList();
    _pending.clear();
    for (final cancel in cancellations) {
      cancel();
    }
  }

  Future<T> _withStorage<T>(Future<T> Function(SessionStore) operation) async {
    final store = ref.read(sessionStoreProvider);
    if (store == null) throw const AppFailure(FailureKind.storage);
    final queued = _storageTail.then((_) => operation(store));
    // Serialize credential writes and deletion across account changes.
    _storageTail = queued.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    try {
      return await queued;
    } catch (_) {
      throw const AppFailure(FailureKind.storage);
    }
  }
}

final class _SessionRequest implements AuthorizedRequest {
  const _SessionRequest(
    this.bearerToken,
    this._isCurrent,
    this._onExpire,
    this._onRelease,
  );

  @override
  final String bearerToken;
  final bool Function() _isCurrent;
  final void Function() _onExpire;
  final void Function() _onRelease;

  @override
  bool get isCurrent => _isCurrent();

  @override
  void expireSession() => _onExpire();

  @override
  void release() => _onRelease();
}
