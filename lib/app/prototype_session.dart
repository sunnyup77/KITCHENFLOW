import 'package:flutter_riverpod/flutter_riverpod.dart';

enum PrototypeRole {
  orderTaker('Order Taker'),
  chef('Chef');

  const PrototypeRole(this.label);

  final String label;
}

final prototypeSessionProvider =
    NotifierProvider<PrototypeSession, PrototypeRole?>(PrototypeSession.new);

class PrototypeSession extends Notifier<PrototypeRole?> {
  @override
  PrototypeRole? build() => null;

  void enter(PrototypeRole role) => state = role;

  void signOut() => state = null;
}
