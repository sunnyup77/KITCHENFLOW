import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/errors/app_failure.dart';
import 'package:kitchenflow/core/network/foodsetu_endpoint.dart';

import 'menu_acceptance_scope_fixture.dart';

void main() {
  final create = FoodSetuEndpoint(FoodSetuOperation.createMenuItem);
  FoodSetuEndpoint patch(int id) =>
      FoodSetuEndpoint(FoodSetuOperation.updateMenuItem, id: id);
  const initial = {
    'name': MenuAcceptanceScope.initialName,
    'price_paise': MenuAcceptanceScope.initialPrice,
  };
  const updated = {
    'name': MenuAcceptanceScope.updatedName,
    'price_paise': MenuAcceptanceScope.updatedPrice,
  };
  final other = _row(11, {'name': 'Existing item', 'price_paise': 2200}, 1);
  final original = _row(25, initial, 1);
  final edited = _row(25, updated, 1);
  final inactive = _row(25, updated, 0);

  test(
    'requires a baseline and exact payload, blocks retries after uncertainty',
    () async {
      var reserved = 0;
      final scope = MenuAcceptanceScope(
        alreadyAttempted: false,
        recordAttempt: () async {
          reserved++;
        },
        report: (_) {},
      );
      await expectLater(
        scope.reserve(create, initial),
        throwsA(isA<AppFailure>()),
      );
      scope.observe(FoodSetuOperation.listMenu, [other]);
      await expectLater(
        scope.reserve(create, {...initial, 'active': 1}),
        throwsA(isA<AppFailure>()),
      );
      await scope.reserve(create, initial);
      scope.observe(FoodSetuOperation.listMenu, [other, original]);
      await expectLater(
        scope.reserve(create, initial),
        throwsA(isA<AppFailure>()),
      );
      await expectLater(
        scope.reserve(patch(25), {'active': 0}),
        throwsA(isA<AppFailure>()),
      );
      expect(reserved, 1);
    },
  );

  test(
    'blocks a pre-existing test name and a previous create attempt',
    () async {
      for (final attempted in [false, true]) {
        final scope = MenuAcceptanceScope(
          alreadyAttempted: attempted,
          recordAttempt: () async => fail('create must stay blocked'),
          report: (_) {},
        );
        scope.observe(FoodSetuOperation.listMenu, [
          other,
          if (!attempted) inactive,
        ]);
        await expectLater(
          scope.reserve(create, initial),
          throwsA(isA<AppFailure>()),
        );
      }
    },
  );

  test(
    'restricts the edit and availability sequence to the returned ID',
    () async {
      final scope = MenuAcceptanceScope(
        alreadyAttempted: false,
        recordAttempt: () async {},
        report: (_) {},
      );
      scope.observe(FoodSetuOperation.listMenu, [other]);
      await scope.reserve(create, initial);
      scope.observe(FoodSetuOperation.createMenuItem, original);
      expect(scope.canEdit(25), isFalse);
      scope.observe(FoodSetuOperation.listMenu, [other, original]);
      expect(scope.canEdit(11), isFalse);
      expect(scope.canEdit(25), isTrue);
      await expectLater(
        scope.reserve(patch(11), updated),
        throwsA(isA<AppFailure>()),
      );
      await expectLater(
        scope.reserve(patch(25), {...updated, 'active': 0}),
        throwsA(isA<AppFailure>()),
      );
      await scope.reserve(patch(25), updated);
      scope.observe(FoodSetuOperation.updateMenuItem, edited);
      await expectLater(
        scope.reserve(patch(25), {'active': 0}),
        throwsA(isA<AppFailure>()),
      );
      scope.observe(FoodSetuOperation.listMenu, [other, edited]);
      await scope.reserve(patch(25), {'active': 0});
      scope.observe(FoodSetuOperation.updateMenuItem, inactive);
      scope.observe(FoodSetuOperation.listMenu, [other, inactive]);
      await scope.reserve(patch(25), {'active': 1});
      scope.observe(FoodSetuOperation.updateMenuItem, edited);
      scope.observe(FoodSetuOperation.listMenu, [other, edited]);
      await scope.reserve(patch(25), {'active': 0});
      scope.observe(FoodSetuOperation.updateMenuItem, inactive);
      scope.observe(FoodSetuOperation.listMenu, [other, inactive]);
      await expectLater(
        scope.reserve(patch(25), {'active': 1}),
        throwsA(isA<AppFailure>()),
      );
    },
  );
}

Map<String, Object> _row(int id, Map<String, Object> values, int active) => {
  'id': id,
  ...values,
  'active': active,
  'created_at': '2026-12-15T00:00:00Z',
};
