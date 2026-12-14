import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'session_store.dart';

final class AndroidSessionStore implements SessionStore {
  const AndroidSessionStore()
    : _storage = const FlutterSecureStorage(
        aOptions: AndroidOptions(
          storageNamespace: 'kitchenflow_session',
          resetOnError: false,
        ),
      );

  @visibleForTesting
  const AndroidSessionStore.withStorage(this._storage);

  static const _key = 'session_credential';
  final FlutterSecureStorage _storage;

  @override
  Future<SessionCredential?> read() async {
    final encoded = await _storage.read(key: _key);
    if (encoded == null) return null;

    try {
      final data = jsonDecode(encoded);
      if (data case {
        'token': final String token,
        'expires_at': final String expiry,
      }) {
        final expiresAt = DateTime.tryParse(expiry);
        if (expiresAt != null && expiresAt.isUtc) {
          final credential = SessionCredential(
            token: token,
            expiresAt: expiresAt,
          );
          if (credential.hasValidToken) return credential;
        }
      }
    } on FormatException {
      // A malformed record cannot be restored. Remove it below.
    }
    await delete();
    return null;
  }

  @override
  Future<void> write(SessionCredential credential) => _storage.write(
    key: _key,
    value: jsonEncode({
      'token': credential.token,
      'expires_at': credential.expiresAt.toUtc().toIso8601String(),
    }),
  );

  @override
  Future<void> delete() => _storage.delete(key: _key);
}
