import 'package:kitchenflow/core/session/session_store.dart';

class TestStore implements SessionStore {
  SessionCredential? saved;
  int deletes = 0;
  bool failRead = false;
  bool failWrite = false;
  bool failDelete = false;
  Future<void> Function()? beforeWrite;

  @override
  Future<SessionCredential?> read() async {
    if (failRead) throw StateError('Fixture private storage failure');
    return saved;
  }

  @override
  Future<void> write(SessionCredential credential) async {
    await beforeWrite?.call();
    if (failWrite) throw StateError('Fixture private storage failure');
    saved = credential;
  }

  @override
  Future<void> delete() async {
    deletes++;
    if (failDelete) throw StateError('Fixture private storage failure');
    saved = null;
  }
}
