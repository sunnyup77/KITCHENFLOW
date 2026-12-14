import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/api_config.dart';
import '../session/session_controller.dart';
import 'api_client.dart';
import 'hosted_auth.dart';

final apiConfigProvider = Provider<ApiConfig>((ref) => ApiConfig());

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    config: ref.watch(apiConfigProvider),
    authorize: ref.watch(productionSessionProvider.notifier).authorize,
    hostedAuth: HostedAuth.forCurrentBuild,
  );
  ref.onDispose(client.close);
  return client;
});
