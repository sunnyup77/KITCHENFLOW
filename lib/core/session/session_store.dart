final class SessionCredential {
  const SessionCredential({required this.token, required this.expiresAt});

  final String token;
  final DateTime expiresAt;

  bool get hasValidToken =>
      token.length == 64 && !_invalidTokenCharacters.hasMatch(token);

  static final _invalidTokenCharacters = RegExp('[^0-9a-f]');
}

abstract interface class SessionStore {
  Future<SessionCredential?> read();

  Future<void> write(SessionCredential credential);

  /// Deletes the session credential only. Order recovery is stored separately.
  Future<void> delete();
}
