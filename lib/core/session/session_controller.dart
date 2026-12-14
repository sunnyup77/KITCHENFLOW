import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/app_failure.dart';
import '../network/api_client.dart';
import 'session_state.dart';
import 'session_store.dart';

final sessionStoreProvider = Provider<SessionStore?>((ref) => null);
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
      final candidate = await _withStorage((store) => store.read());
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
      return SessionCandidate(generation, candidate);
    } on AppFailure catch (error) {
      verificationUnavailable(generation, error);
      rethrow;
    }
  }

  // Only a future authentication service can call this after verified identity.
  Future<void> acceptVerified({
    required int verificationGeneration,
    required int accountId,
    required SessionCredential credential,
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
        await store.write(credential);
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
