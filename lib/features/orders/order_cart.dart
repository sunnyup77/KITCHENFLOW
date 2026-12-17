import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/errors/app_failure.dart';
import '../../core/session/connectivity_state.dart';
import '../../core/session/network_link_provider.dart';
import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';
import '../menu/menu_item.dart';
import '../menu/menu_repository.dart';
import 'order_repository.dart';

abstract interface class OrderDraftStore {
  Future<String?> read(int staff);
  Future<void> write(int staff, String value);
  Future<void> remove(int staff);
}

final orderDraftStoreProvider = Provider<OrderDraftStore>((ref) {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return const _AndroidOrderDraftStore();
  }
  return _MemoryOrderDraftStore();
});

final class _AndroidOrderDraftStore implements OrderDraftStore {
  const _AndroidOrderDraftStore();

  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(
      storageNamespace: 'kitchenflow_order_drafts',
      resetOnError: false,
    ),
  );

  String _key(int staff) => 'draft_v1_$staff';

  @override
  Future<String?> read(int staff) => _storage.read(key: _key(staff));
  @override
  Future<void> write(int staff, String value) =>
      _storage.write(key: _key(staff), value: value);
  @override
  Future<void> remove(int staff) => _storage.delete(key: _key(staff));
}

final class _MemoryOrderDraftStore implements OrderDraftStore {
  final _drafts = <int, String>{};

  @override
  Future<String?> read(int staff) async => _drafts[staff];
  @override
  Future<void> write(int staff, String value) async => _drafts[staff] = value;
  @override
  Future<void> remove(int staff) async => _drafts.remove(staff);
}

typedef CartLine = ({
  int id,
  String name,
  int price,
  int quantity,
  String notes,
});

enum OrderService { table, takeaway }

final class OrderCart {
  const OrderCart({
    this.lines = const [],
    this.service = OrderService.table,
    this.reference = '',
    this.notes = '',
    this.pendingId,
    this.pendingPayload,
  });

  final List<CartLine> lines;
  final OrderService service;
  final String reference;
  final String notes;
  final String? pendingId;
  final String? pendingPayload;

  int get total =>
      lines.fold(0, (sum, line) => sum + line.quantity * line.price);
  int get quantity => lines.fold(0, (sum, line) => sum + line.quantity);
  String get overallNotes {
    final label = service == OrderService.table ? 'Table' : 'Takeaway';
    final extra = notes.trim();
    return '$label: ${reference.trim()}${extra.isEmpty ? '' : '\n$extra'}';
  }

  String? get validation {
    if (lines.isEmpty) return 'Select at least one dish.';
    if (lines.length > 50) return 'An order can contain up to 50 dishes.';
    if (reference.trim().isEmpty || reference.contains(RegExp(r'[\r\n]'))) {
      return 'Enter a table number or a short takeaway reference.';
    }
    if (utf8.encode(overallNotes).length > 500) {
      return 'Table or takeaway and order notes must fit in 500 UTF-8 bytes.';
    }
    if (lines.any(
      (line) =>
          line.quantity < 1 ||
          line.quantity > 99 ||
          utf8.encode(line.notes.trim()).length > 250,
    )) {
      return 'Use 1–99 per dish and at most 250 UTF-8 bytes for its notes.';
    }
    if (total > 100000000) return 'The order exceeds the maximum total.';
    return null;
  }

  Map<String, Object?> _payload(String id) => {
    'client_order_id': id,
    'items': [
      for (final line in lines)
        {
          'menu_item_id': line.id,
          'quantity': line.quantity,
          'notes': line.notes.trim(),
        },
    ],
    'notes': overallNotes,
  };

  OrderCart withLines(List<CartLine> value) => OrderCart(
    lines: List.unmodifiable(value),
    service: service,
    reference: reference,
    notes: notes,
  );

  OrderCart withPending(String? value) => OrderCart(
    lines: lines,
    service: service,
    reference: reference,
    notes: notes,
    pendingId: value,
    pendingPayload: value == null ? null : jsonEncode(_payload(value)),
  );

  Map<String, Object?> get payload =>
      jsonDecode(pendingPayload!) as Map<String, Object?>;

  String encode() => jsonEncode({
    'lines': [
      for (final line in lines)
        [line.id, line.name, line.price, line.quantity, line.notes],
    ],
    'service': service.name,
    'reference': reference,
    'notes': notes,
    'pending_id': pendingId,
    'pending_payload': pendingPayload,
  });

  static OrderCart decode(String value) {
    final data = jsonDecode(value) as Map<String, dynamic>;
    final lines = (data['lines'] as List).map((value) {
      if (value
          case [
            final int id,
            final String name,
            final int price,
            final int quantity,
            final String notes,
          ]
          when id > 0 && price >= 0 && quantity >= 1 && quantity <= 99) {
        return (
          id: id,
          name: name,
          price: price,
          quantity: quantity,
          notes: notes,
        );
      }
      throw const FormatException('Invalid cart line');
    });
    final cart = OrderCart(
      lines: List.unmodifiable(lines),
      service: OrderService.values.byName(data['service'] as String),
      reference: data['reference'] as String,
      notes: data['notes'] as String,
      pendingId: data['pending_id'] as String?,
      pendingPayload: data['pending_payload'] as String?,
    );
    if ((cart.pendingId == null) != (cart.pendingPayload == null) ||
        (cart.pendingId != null &&
            (cart.validation != null ||
                cart.payload['client_order_id'] != cart.pendingId))) {
      throw const FormatException('Invalid pending order');
    }
    return cart;
  }
}

final orderCartProvider =
    AsyncNotifierProvider.autoDispose<OrderCartController, OrderCart>(
      OrderCartController.new,
    );

class OrderCartController extends AsyncNotifier<OrderCart> {
  CancelToken? _operation;

  @override
  Future<OrderCart> build() async {
    ref.onDispose(() => _operation?.cancel());
    final session = ref.watch(productionSessionProvider);
    if (!session.isVerified ||
        session.role != StaffRole.orderTaker ||
        session.accountId == null) {
      throw const AppFailure(FailureKind.unauthorized);
    }
    final store = ref.watch(orderDraftStoreProvider);
    try {
      final encoded = await store.read(session.accountId!);
      return encoded == null ? const OrderCart() : OrderCart.decode(encoded);
    } catch (_) {
      throw const AppFailure(FailureKind.storage);
    }
  }

  Future<void> save(OrderCart next) async {
    await _run((current, persist, _) async {
      if (current.pendingId != null || next.pendingId != null) {
        throw const AppFailure(FailureKind.conflict);
      }
      await persist(next);
    });
  }

  Future<RestaurantOrder> submit() => _run((
    current,
    persist,
    cancellation,
  ) async {
    final repository = ref.read(orderRepositoryProvider);
    final menu = ref.read(menuRepositoryProvider);
    if (repository == null || !repository.canCreate) {
      throw const AppFailure(FailureKind.networkDisabled);
    }
    if (ref.read(networkLinkProvider).asData?.value ==
        NetworkLink.unavailable) {
      throw const AppFailure(FailureKind.networkUnavailable);
    }
    final validation = current.validation;
    if (validation != null) throw OrderCartIssue(validation);
    var pending = current;
    final recovering = current.pendingId != null;
    if (!recovering) {
      final latest = {
        for (final item in await menu.list(cancellation)) item.id: item,
      };
      final updated = <CartLine>[];
      for (final line in current.lines) {
        final item = latest[line.id];
        if (item == null || !item.active) {
          throw const OrderCartIssue(
            'A dish is no longer available. Remove it and review the order.',
          );
        }
        updated.add(cartLine(item, line.quantity, line.notes));
      }
      if (!listEquals(updated, current.lines)) {
        await persist(current.withLines(updated));
        throw const OrderCartIssue(
          'The menu changed. Review the updated dishes and prices.',
        );
      }
      pending = current.withPending(_newUuid());
      await persist(pending);
    }
    RestaurantOrder order;
    try {
      order = await repository.create(pending.payload, cancellation);
    } on AppFailure catch (failure) {
      // A later rejection cannot disprove that an earlier attempt created it.
      if (!recovering &&
          {400, 403, 413, 422}.contains(failure.statusCode) &&
          failure.kind != FailureKind.invalidResponse) {
        await persist(pending.withPending(null));
      }
      rethrow;
    }
    await persist(const OrderCart());
    return order;
  });

  Future<T> _run<T>(
    Future<T> Function(OrderCart, Future<void> Function(OrderCart), CancelToken)
    operation,
  ) async {
    final current = state.asData?.value;
    final session = ref.read(productionSessionProvider);
    final staff = session.accountId;
    if (_operation != null ||
        current == null ||
        staff == null ||
        !session.isVerified ||
        session.role != StaffRole.orderTaker) {
      throw const AppFailure(FailureKind.cancelled);
    }
    final store = ref.read(orderDraftStoreProvider);
    final cancellation = _operation = CancelToken();
    final sessionListener = ref.listen(productionSessionProvider, (old, next) {
      if (next.generation != session.generation || !next.isVerified) {
        cancellation.cancel();
      }
    });
    try {
      return await operation(current, (value) async {
        if (!ref.mounted || cancellation.isCancelled) {
          throw const AppFailure(FailureKind.cancelled);
        }
        try {
          if (value.lines.isEmpty &&
              value.pendingId == null &&
              value.reference.isEmpty &&
              value.notes.isEmpty) {
            await store.remove(staff);
          } else {
            await store.write(staff, value.encode());
          }
        } catch (_) {
          throw const AppFailure(FailureKind.storage);
        }
        if (ref.mounted && !cancellation.isCancelled) state = AsyncData(value);
      }, cancellation);
    } finally {
      sessionListener.close();
      if (identical(_operation, cancellation)) _operation = null;
    }
  }
}

CartLine cartLine(MenuItem item, int quantity, String notes) => (
  id: item.id,
  name: item.name,
  price: item.pricePaise,
  quantity: quantity,
  notes: notes,
);

final class OrderCartIssue implements Exception {
  const OrderCartIssue(this.message);
  final String message;
}

String _newUuid() {
  final random = Random.secure();
  final bytes = List.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-'
      '${hex.substring(16, 20)}-${hex.substring(20)}';
}
