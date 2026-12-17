import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_client_provider.dart';
import '../../core/network/foodsetu_endpoint.dart';
import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';

enum OrderStatus {
  newOrder('NEW', 'New'),
  preparing('PREPARING', 'Preparing'),
  ready('READY', 'Ready'),
  completed('COMPLETED', 'Completed'),
  rejected('REJECTED', 'Rejected'),
  cancelled('CANCELLED', 'Cancelled');

  const OrderStatus(this.wire, this.label);
  final String wire;
  final String label;
  bool get active => index <= ready.index;
  bool get needsReason => this == rejected || this == cancelled;

  static OrderStatus decode(String value) => values.firstWhere(
    (status) => status.wire == value,
    orElse: () => throw const FormatException('Unknown order status'),
  );
}

typedef OrderLine = ({
  int menuId,
  String name,
  int quantity,
  String notes,
  int? price,
});

final class RestaurantOrder {
  RestaurantOrder._({
    required this.id,
    required this.status,
    required this.notes,
    required this.revision,
    required this.createdAt,
    required this.updatedAt,
    required this.statusNote,
    required this.lines,
    this.creator,
    this.total,
    this.clientId,
  });

  final int id;
  final OrderStatus status;
  final String notes;
  final int revision;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String statusNote;
  final List<OrderLine> lines;
  final int? creator;
  final int? total;
  final String? clientId;

  String? get serviceLabel {
    final line = notes.split('\n').first.trim();
    return (line.startsWith('Table: ') || line.startsWith('Takeaway: ')) &&
            line.split(': ').last.trim().isNotEmpty
        ? line
        : null;
  }

  List<OrderStatus> actions(StaffRole role) => switch ((role, status)) {
    (StaffRole.orderTaker, OrderStatus.newOrder) => [OrderStatus.cancelled],
    (StaffRole.orderTaker, OrderStatus.ready) => [OrderStatus.completed],
    (StaffRole.chef, OrderStatus.newOrder) => [
      OrderStatus.preparing,
      OrderStatus.rejected,
    ],
    (StaffRole.chef, OrderStatus.preparing) => [OrderStatus.ready],
    _ => [],
  };

  static RestaurantOrder decode(Object? value, StaffRole role) {
    if (value
        case {
          'id': final int id,
          'status': final String status,
          'notes': final String notes,
          'revision': final int revision,
          'created_at': final String created,
          'updated_at': final String updated,
          'status_note': final String statusNote,
          'items': final List<Object?> items,
        }
        when id > 0 && id <= 4294967295 && revision > 0) {
      final createdAt = DateTime.tryParse(created);
      final updatedAt = DateTime.tryParse(updated);
      if (createdAt == null || updatedAt == null) {
        throw const FormatException('Invalid order timestamps');
      }
      final data = value as Map;
      final staff = role == StaffRole.orderTaker;
      final creator = staff ? data['created_by'] : null;
      final total = staff ? data['total_paise'] : null;
      final clientId = staff ? data['client_order_id'] : null;
      if (staff &&
          (creator is! int ||
              creator < 1 ||
              total is! int ||
              total < 0 ||
              clientId is! String ||
              clientId.isEmpty)) {
        throw const FormatException('Invalid Order Taker order');
      }
      return RestaurantOrder._(
        id: id,
        status: OrderStatus.decode(status),
        notes: notes,
        revision: revision,
        createdAt: createdAt,
        updatedAt: updatedAt,
        statusNote: statusNote,
        lines: List.unmodifiable(items.map((item) => _line(item, staff))),
        creator: creator as int?,
        total: total as int?,
        clientId: clientId as String?,
      );
    }
    throw const FormatException('Invalid order');
  }

  static OrderLine _line(Object? value, bool staff) {
    if (value
        case {
          'menu_item_id': final int menuId,
          'name': final String name,
          'quantity': final int quantity,
          'notes': final String notes,
        }
        when menuId > 0 && quantity >= 1 && quantity <= 99) {
      final price = staff ? (value as Map)['price_paise'] : null;
      if (staff && (price is! int || price < 0)) {
        throw const FormatException('Invalid order item price');
      }
      return (
        menuId: menuId,
        name: name,
        quantity: quantity,
        notes: notes,
        price: price as int?,
      );
    }
    throw const FormatException('Invalid order item');
  }
}

typedef OrderPage = ({List<RestaurantOrder> orders, bool hasMore});

final orderRepositoryProvider = Provider<OrderRepository?>((ref) {
  final session = ref.watch(productionSessionProvider);
  final role = session.role;
  final staffId = session.accountId;
  if (!session.isVerified || role == null || staffId == null) return null;
  final client = ref.watch(apiClientProvider);
  return OrderRepository(client, role, staffId, () {
    final current = ref.read(productionSessionProvider);
    return current.isVerified && current.generation == session.generation;
  });
});

final class OrderRepository {
  const OrderRepository(this._client, this.role, this.staffId, this._valid);

  final ApiClient _client;
  final StaffRole role;
  final int staffId;
  final bool Function() _valid;

  bool get canRead =>
      _client.hasTransportFor(FoodSetuOperation.listOrders) &&
      _client.hasTransportFor(FoodSetuOperation.orderDetails);
  bool get canUpdate =>
      canRead && _client.hasTransportFor(FoodSetuOperation.updateOrderStatus);
  bool get canCreate =>
      role == StaffRole.orderTaker &&
      _client.hasTransportFor(FoodSetuOperation.createOrder);

  Future<OrderPage> list(
    OrderFilter filter,
    int page,
    CancelToken cancellation,
  ) {
    _requireSession();
    return _client.request(
      FoodSetuEndpoint(
        FoodSetuOperation.listOrders,
        status: filter,
        page: page,
      ),
      cancelToken: cancellation,
      decode: (value) {
        if (value
            case {
              'orders': final List<Object?> orders,
              'page': final int actualPage,
              'has_more': final bool hasMore,
            }
            when actualPage == page && orders.length <= 50) {
          // The server can return a mixed page. Do not decode or retain records
          // that have no verified relationship to this Order Taker.
          final visible = [
            for (final order in orders)
              if (role == StaffRole.chef ||
                  (order is Map && order['created_by'] == staffId))
                RestaurantOrder.decode(order, role),
          ];
          return (orders: List.unmodifiable(visible), hasMore: hasMore);
        }
        throw const FormatException('Invalid order page');
      },
    );
  }

  Future<RestaurantOrder> details(
    RestaurantOrder known,
    CancelToken cancellation,
  ) {
    _requireAccess(known);
    return _client.request(
      FoodSetuEndpoint(FoodSetuOperation.orderDetails, id: known.id),
      cancelToken: cancellation,
      decode: (data) => _decodeOwned(data, known.id),
    );
  }

  Future<RestaurantOrder> change(
    RestaurantOrder current,
    OrderStatus next,
    String reason,
    CancelToken cancellation,
  ) {
    _requireAccess(current);
    if (!canUpdate ||
        !current.actions(role).contains(next) ||
        (next.needsReason && reason.trim().isEmpty) ||
        utf8.encode(reason.trim()).length > 250) {
      throw const AppFailure(FailureKind.validation);
    }
    return _client.request(
      FoodSetuEndpoint(FoodSetuOperation.updateOrderStatus, id: current.id),
      body: {
        'status': next.wire,
        'revision': current.revision,
        if (reason.trim().isNotEmpty) 'note': reason.trim(),
      },
      cancelToken: cancellation,
      decode: (data) {
        final result = _decodeOwned(data, current.id);
        if (result.revision <= current.revision || result.status != next) {
          throw const FormatException('Unconfirmed order transition');
        }
        return result;
      },
    );
  }

  Future<RestaurantOrder> create(
    Map<String, Object?> payload,
    CancelToken cancellation,
  ) {
    _requireSession();
    if (!canCreate) throw const AppFailure(FailureKind.networkDisabled);
    return _client.request(
      FoodSetuEndpoint(FoodSetuOperation.createOrder),
      body: payload,
      cancelToken: cancellation,
      decode: (data) {
        final created = _decodeOwned(data);
        if (created.clientId != payload['client_order_id']) {
          throw const FormatException('Unexpected client order ID');
        }
        return created;
      },
    );
  }

  RestaurantOrder _decodeOwned(Object? data, [int? expectedId]) {
    final order = RestaurantOrder.decode(data, role);
    if ((expectedId != null && order.id != expectedId) ||
        (role == StaffRole.orderTaker && order.creator != staffId)) {
      throw const FormatException('Unexpected order scope');
    }
    return order;
  }

  void _requireSession() {
    if (!_valid()) throw const AppFailure(FailureKind.unauthorized);
  }

  void _requireAccess(RestaurantOrder order) {
    _requireSession();
    if (role == StaffRole.orderTaker && order.creator != staffId) {
      throw const AppFailure(FailureKind.forbidden);
    }
  }
}
