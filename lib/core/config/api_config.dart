import '../errors/app_failure.dart';

final class ApiConfig {
  ApiConfig({
    Uri? baseUri,
    this.connectTimeout = const Duration(seconds: 10),
    this.receiveTimeout = const Duration(seconds: 30),
  }) : baseUri = baseUri ?? foodSetuBase {
    requireApprovedDestination(this.baseUri);
    if (this.baseUri.path != foodSetuBase.path ||
        this.baseUri.hasQuery ||
        connectTimeout <= Duration.zero ||
        receiveTimeout <= Duration.zero) {
      throw const AppFailure(FailureKind.invalidDestination);
    }
  }

  static final foodSetuBase = Uri.https(
    'foodsetu-api.shinraisystems.com',
    '/api/v1/',
  );

  final Uri baseUri;
  final Duration connectTimeout;
  final Duration receiveTimeout;

  void requireApprovedDestination(Uri destination) {
    if (destination.scheme != 'https' ||
        destination.host != foodSetuBase.host ||
        destination.port != foodSetuBase.port ||
        destination.authority.contains('@') ||
        destination.hasFragment ||
        !destination.path.startsWith(foodSetuBase.path) ||
        destination.pathSegments.any(
          (segment) =>
              segment == '.' ||
              segment == '..' ||
              segment.contains('/') ||
              segment.contains('\\'),
        )) {
      throw const AppFailure(FailureKind.invalidDestination);
    }
  }
}
