import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/config/api_config.dart';
import 'package:kitchenflow/core/errors/app_failure.dart';
import 'package:kitchenflow/core/network/api_client.dart';
import 'package:kitchenflow/core/network/foodsetu_endpoint.dart';
import 'package:kitchenflow/core/network/hosted_auth.dart';

void main() {
  test('the hosted review allows registration and the other authentication operations only', () {
    Set<FoodSetuOperation> allowed(HostedAuth scope) =>
        FoodSetuOperation.values.where(scope.allows).toSet();

    expect(allowed(HostedAuth.disabled), isEmpty);
    expect(allowed(HostedAuth.review), {
      FoodSetuOperation.register,
      FoodSetuOperation.login,
      FoodSetuOperation.me,
      FoodSetuOperation.logout,
    });
    expect(HostedAuth.forCurrentBuild, HostedAuth.disabled);
  });

  test(
    'requests outside the hosted scope cannot acquire bearer authorization',
    () async {
      var authorizationAttempts = 0;
      final client = ApiClient(
        config: ApiConfig(),
        authorize: (_) {
          authorizationAttempts++;
          return null;
        },
        hostedAuth: HostedAuth.review,
        reportFailure: (_, _) {},
      );
      addTearDown(client.close);

      for (final operation in [
        FoodSetuOperation.listMenu,
        FoodSetuOperation.listOrders,
        FoodSetuOperation.createOrder,
      ]) {
        await expectLater(
          client.request(FoodSetuEndpoint(operation), decode: (data) => data),
          throwsA(
            isA<AppFailure>().having(
              (failure) => failure.kind,
              'kind',
              FailureKind.networkDisabled,
            ),
          ),
        );
      }
      expect(authorizationAttempts, 0);
    },
  );
}
