import '../errors/app_failure.dart';

enum StaffRole {
  orderTaker('ORDER_TAKER', 'Order Taker'),
  chef('CHEF', 'Chef');

  const StaffRole(this.wireName, this.label);

  final String wireName;
  final String label;

  static StaffRole fromWire(String value) => switch (value) {
    'ORDER_TAKER' => orderTaker,
    'CHEF' => chef,
    _ => throw const FormatException('Unknown staff role'),
  };
}

enum SessionStatus {
  unverified,
  signedOut,
  verified,
  expired,
  verificationUnavailable,
}

final class SessionState {
  const SessionState({
    required this.status,
    required this.generation,
    this.accountId,
    this.role,
    this.displayName,
    this.mobileNumber,
    this.failure,
  });

  final SessionStatus status;
  final int generation;
  final int? accountId;
  final StaffRole? role;
  final String? displayName;
  final String? mobileNumber;
  final AppFailure? failure;

  bool get isVerified => status == SessionStatus.verified;
}
