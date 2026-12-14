import '../errors/app_failure.dart';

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
    this.failure,
  });

  final SessionStatus status;
  final int generation;
  final int? accountId;
  final AppFailure? failure;

  bool get isVerified => status == SessionStatus.verified;
}
