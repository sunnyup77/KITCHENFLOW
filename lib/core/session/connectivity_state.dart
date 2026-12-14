import '../errors/app_failure.dart';
import 'session_state.dart';

enum NetworkLink { unknown, available, unavailable }

enum BackendAvailability { unknown, reachable, unavailable }

final class ConnectivityState {
  const ConnectivityState({
    this.link = NetworkLink.unknown,
    this.backend = BackendAvailability.unknown,
  });

  final NetworkLink link;
  final BackendAvailability backend;

  AppFailure? get failure => switch ((link, backend)) {
    (NetworkLink.unavailable, _) => const AppFailure(
      FailureKind.networkUnavailable,
    ),
    (_, BackendAvailability.unavailable) => const AppFailure(
      FailureKind.server,
    ),
    _ => null,
  };

  bool allowsOperationalAccess(SessionState session) =>
      link == NetworkLink.available &&
      backend == BackendAvailability.reachable &&
      session.isVerified;
}
