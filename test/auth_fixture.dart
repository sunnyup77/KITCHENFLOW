import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/app/kitchenflow_app.dart';
import 'package:kitchenflow/core/network/api_client.dart';
import 'package:kitchenflow/core/network/api_client_provider.dart';
import 'package:kitchenflow/core/network/foodsetu_endpoint.dart';
import 'package:kitchenflow/core/session/session_controller.dart';
import 'package:kitchenflow/core/session/session_store.dart';

import 'core/fake_transport.dart';

ProviderScope authFixtureApp({
  SessionStore? store,
  FakeTransport? transport,
  DateTime Function()? clock,
}) => ProviderScope(
  overrides: [
    sessionStoreProvider.overrideWithValue(store),
    if (clock != null) sessionClockProvider.overrideWithValue(clock),
    if (transport != null)
      apiClientProvider.overrideWith((ref) {
        final client = ApiClient.withTestAdapter(
          config: ref.read(apiConfigProvider),
          authorize: ref.read(productionSessionProvider.notifier).authorize,
          adapter: transport,
          allowedOperations: const {
            FoodSetuOperation.register,
            FoodSetuOperation.login,
            FoodSetuOperation.me,
            FoodSetuOperation.logout,
          },
          reportFailure: (_, _) {},
        );
        ref.onDispose(client.close);
        return client;
      }),
  ],
  child: const KitchenFlowApp(),
);

Future<void> settleStartup(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 1700));
  await tester.pumpAndSettle();
}
