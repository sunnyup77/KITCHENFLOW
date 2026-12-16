import 'package:flutter/foundation.dart';
import 'package:kitchenflow/core/config/api_config.dart';
import 'package:kitchenflow/core/errors/app_failure.dart';
import 'package:kitchenflow/core/network/foodsetu_endpoint.dart';
import 'package:kitchenflow/features/menu/menu_item.dart';

typedef _MenuRow = ({String name, int price, bool active, String createdAt});

/// Retains the original one-item acceptance policy for isolated regression tests.
final class MenuAcceptanceScope {
  MenuAcceptanceScope({
    required bool alreadyAttempted,
    required this.recordAttempt,
    required this.report,
  }) : _attempted = alreadyAttempted;

  static const initialName = 'KitchenFlow TEST Item';
  static const updatedName = 'KitchenFlow TEST Updated';
  static const initialPrice = 1000;
  static const updatedPrice = 1550;
  static const _denied = AppFailure(FailureKind.forbidden);

  final Future<void> Function() recordAttempt;
  final void Function(String) report;
  Map<int, _MenuRow>? _baseline;
  Map<int, _MenuRow>? _latest;
  int? _createdId;
  String? _createdAt;
  bool _attempted;
  bool _editAttempted = false;
  bool _edited = false;
  bool _deactivated = false;
  bool _reactivationAttempted = false;
  bool _cleanupOnly = false;
  String? _pendingPatch;

  bool get canCreate =>
      !_attempted &&
      _baseline?.values.any(_usesTestName) == false &&
      _latest?.values.any(_usesTestName) == false;

  static bool _usesTestName(_MenuRow row) {
    final name = row.name.trim().toLowerCase();
    return name == initialName.toLowerCase() ||
        name == updatedName.toLowerCase();
  }

  _MenuRow? get _confirmedRow {
    final row = _latest?[_createdId];
    if (row == null || row.createdAt != _createdAt) return null;
    final initial = row.name == initialName && row.price == initialPrice;
    final updated = row.name == updatedName && row.price == updatedPrice;
    return initial || updated ? row : null;
  }

  bool canEdit(int id) => id == _createdId && _confirmedRow != null;

  Future<void> reserve(
    FoodSetuEndpoint endpoint,
    Map<String, Object?> body,
  ) async {
    if (endpoint.operation == FoodSetuOperation.createMenuItem) {
      if (!canCreate ||
          !mapEquals(body, {
            'name': initialName,
            'price_paise': initialPrice,
          })) {
        throw _denied;
      }
      _attempted = true;
      _latest = null;
      try {
        await recordAttempt();
      } catch (_) {
        throw const AppFailure(FailureKind.storage);
      }
      return;
    }
    final row = _confirmedRow;
    if (endpoint.operation != FoodSetuOperation.updateMenuItem ||
        endpoint.resolve(ApiConfig()).pathSegments.last != '$_createdId' ||
        row == null) {
      throw _denied;
    }

    if (mapEquals(body, {'active': 0}) && row.active) {
      _pendingPatch = _edited && !_deactivated && !_cleanupOnly
          ? 'deactivate'
          : 'cleanup';
      if (_pendingPatch == 'cleanup') _cleanupOnly = true;
    } else if (!_cleanupOnly &&
        !_editAttempted &&
        row.name == initialName &&
        row.active &&
        mapEquals(body, {'name': updatedName, 'price_paise': updatedPrice})) {
      _editAttempted = true;
      _pendingPatch = 'edit';
    } else if (!_cleanupOnly &&
        _deactivated &&
        !_reactivationAttempted &&
        row.name == updatedName &&
        !row.active &&
        mapEquals(body, {'active': 1})) {
      _reactivationAttempted = true;
      _pendingPatch = 'reactivate';
    } else {
      throw _denied;
    }
    _latest = null; // Require GET before any further mutation.
  }

  void observe(FoodSetuOperation operation, Object? data) {
    if (operation == FoodSetuOperation.listMenu) {
      final current = Map<int, _MenuRow>.fromEntries((data as List).map(_row));
      _latest = current;
      final first = _baseline == null;
      final baseline = _baseline ??= current;
      final unrelated = Map.of(current)..remove(_createdId);
      final changed = baseline.keys.where(
        (id) => baseline[id] != unrelated[id],
      );
      final added = unrelated.keys.where((id) => !baseline.containsKey(id));
      final active = current.values.where((item) => item.active).length;
      final matches = current.entries.where(
        (entry) => _usesTestName(entry.value),
      );
      _log(
        '${first ? 'baseline' : 'read'} total=${current.length} '
        'active=$active inactive=${current.length - active} '
        'ids=${current.keys.join(',')} test_ids=${matches.map((row) => row.key).join(',')} '
        'changed_ids=${changed.join(',')} added_ids=${added.join(',')}',
      );
      if (_createdId case final id?) {
        if (current[id] case final row?) _logRow('confirmed_get', id, row);
      }
      return;
    }

    final row = _row(data);
    final id = row.key;
    final item = row.value;
    if (operation == FoodSetuOperation.createMenuItem) {
      if (_baseline?.containsKey(id) != false ||
          id > maximumMenuPathId ||
          item.name != initialName ||
          item.price != initialPrice) {
        throw const AppFailure(FailureKind.invalidResponse);
      }
      _createdId = id;
      _createdAt = item.createdAt;
      _logRow('created', id, item);
      return;
    }
    final action = _pendingPatch;
    _pendingPatch = null;
    if (item.createdAt != _createdAt) {
      throw const AppFailure(FailureKind.invalidResponse);
    }
    final updated = item.name == updatedName && item.price == updatedPrice;
    if (action == 'edit') _edited = updated && item.active;
    if (action == 'deactivate') _deactivated = updated && !item.active;
    _logRow(action ?? 'patch', id, item);
  }

  MapEntry<int, _MenuRow> _row(Object? data) {
    final item = MenuItem.decode(data);
    return MapEntry(item.id, (
      name: item.name,
      price: item.pricePaise,
      active: item.active,
      createdAt: (data as Map)['created_at'] as String,
    ));
  }

  void _logRow(String action, int id, _MenuRow item) {
    final label = item.name == initialName
        ? 'initial'
        : item.name == updatedName
        ? 'updated'
        : 'unexpected';
    _log(
      '$action id=$id name=$label price_paise=${item.price} '
      'active=${item.active ? 1 : 0}',
    );
  }

  void _log(String message) => report('KitchenFlowMenuAcceptance $message');
}
