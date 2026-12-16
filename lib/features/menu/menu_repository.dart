import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_client_provider.dart';
import '../../core/network/foodsetu_endpoint.dart';
import 'menu_item.dart';

final menuRepositoryProvider = Provider<MenuRepository>(
  (ref) => MenuRepository(ref.watch(apiClientProvider)),
);

final class MenuRepository {
  const MenuRepository(this._client);

  final ApiClient _client;

  bool get canRead => _client.hasTransportFor(FoodSetuOperation.listMenu);
  bool get canCreate =>
      canRead && _client.hasTransportFor(FoodSetuOperation.createMenuItem);
  bool get canEdit =>
      canRead && _client.hasTransportFor(FoodSetuOperation.updateMenuItem);

  Future<List<MenuItem>> list(CancelToken cancellation) => _client.request(
    FoodSetuEndpoint(FoodSetuOperation.listMenu),
    cancelToken: cancellation,
    decode: (data) {
      if (data is! List) throw const FormatException('Invalid menu list');
      final items = data.map(MenuItem.decode).toList(growable: false);
      if (items.map((item) => item.id).toSet().length != items.length) {
        throw const FormatException('Duplicate menu item ID');
      }
      return List.unmodifiable(items);
    },
  );

  Future<MenuItem> create(MenuDraft draft, CancelToken cancellation) async {
    if (!canCreate) throw const AppFailure(FailureKind.networkDisabled);
    _validate(draft);
    return _client.request(
      FoodSetuEndpoint(FoodSetuOperation.createMenuItem),
      body: draft.toCreate(),
      cancelToken: cancellation,
      decode: MenuItem.decode,
    );
  }

  Future<MenuItem> update(
    MenuItem original,
    MenuDraft draft,
    CancelToken cancellation,
  ) async {
    if (!canEdit) {
      throw const AppFailure(FailureKind.networkDisabled);
    }
    _validate(draft);
    final changes = draft.changesFrom(original);
    if (original.id < 1 || original.id > maximumMenuPathId || changes.isEmpty) {
      throw const AppFailure(FailureKind.validation);
    }
    return _client.request(
      FoodSetuEndpoint(FoodSetuOperation.updateMenuItem, id: original.id),
      body: changes,
      cancelToken: cancellation,
      decode: (data) {
        final item = MenuItem.decode(data);
        if (item.id != original.id) {
          throw const FormatException('Unexpected menu item ID');
        }
        return item;
      },
    );
  }

  void _validate(MenuDraft draft) {
    if (menuNameError(draft.name) != null ||
        draft.pricePaise < 0 ||
        draft.pricePaise > maximumMenuPricePaise) {
      throw const AppFailure(FailureKind.validation);
    }
  }
}
