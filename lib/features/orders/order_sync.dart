import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../core/network/foodsetu_endpoint.dart';
import '../../core/session/connectivity_state.dart';
import '../../core/session/network_link_provider.dart';
import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';
import 'order_repository.dart';

final orderForegroundProvider = StreamProvider.autoDispose<bool>((ref) {
  final changes = StreamController<bool>();
  final binding = WidgetsBinding.instance;
  final lifecycle = AppLifecycleListener(
    onStateChange: (value) => changes.add(value == AppLifecycleState.resumed),
  );
  final initial = binding.lifecycleState;
  changes.add(initial == null || initial == AppLifecycleState.resumed);
  ref.onDispose(() {
    lifecycle.dispose();
    unawaited(changes.close());
  });
  return changes.stream.distinct();
});

final orderSyncProvider = Provider.autoDispose<OrderSync?>((ref) {
  final repository = ref.watch(orderRepositoryProvider);
  if (repository == null || !repository.canRead) return null;
  final sync = OrderSync(repository, clock: ref.read(sessionClockProvider));
  ref.onDispose(sync.dispose);
  ref.listen(orderForegroundProvider, (_, next) {
    sync.setForeground(next.asData?.value ?? false);
  }, fireImmediately: true);
  ref.listen(networkLinkProvider, (_, next) {
    final link = next.asData?.value;
    if (link != null) sync.setOnline(link != NetworkLink.unavailable);
  }, fireImmediately: true);
  return sync;
});

final orderSyncStateProvider = StreamProvider.autoDispose<OrderSyncState>((
  ref,
) {
  return ref.watch(orderSyncProvider)?.states ?? const Stream.empty();
});

enum OrderNoticeKind { newOrder, cancelled, preparing, ready, rejected }

typedef OrderNotice = ({RestaurantOrder order, OrderNoticeKind kind});

final class OrderSyncState {
  const OrderSyncState({
    this.active,
    this.history,
    this.activeHasMore = false,
    this.historyHasMore = false,
    this.activeError,
    this.historyError,
    this.ordersById = const {},
    this.notices = const [],
  });

  final List<RestaurantOrder>? active;
  final List<RestaurantOrder>? history;
  final bool activeHasMore;
  final bool historyHasMore;
  final AppFailure? activeError;
  final AppFailure? historyError;
  final Map<int, RestaurantOrder> ordersById;
  final List<OrderNotice> notices;
}

final class OrderSync {
  OrderSync(this.repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final OrderRepository repository;
  final DateTime Function() _clock;
  final _events = StreamController<OrderSyncState>.broadcast();
  final _known = <int, RestaurantOrder>{};
  final _missing = <int>{};
  final _details = Queue<_DetailRead>();
  final _history = <int, RestaurantOrder>{};
  final _active = <int, RestaurantOrder>{};
  OrderSyncState snapshot = const OrderSyncState();
  CancelToken? _request;
  Timer? _timer;
  DateTime? _baseline;
  DateTime? _newestCreated;
  int _newestId = 0;
  int _activePages = 10;
  int _historyPages = 1;
  int _failures = 0;
  bool _hasActive = false;
  bool _hasHistory = false;
  bool _activeHasMore = false;
  bool _historyHasMore = false;
  bool _foreground = false;
  bool _online = false;
  bool _closed = false;
  bool _pollDue = true;
  bool _historyDue = false;
  bool _running = false;
  bool _blocked = false;
  AppFailure? _activeError;
  AppFailure? _historyError;

  Stream<OrderSyncState> get states => Stream.multi((listener) {
    final subscription = _events.stream.listen(
      listener.add,
      onDone: listener.close,
    );
    listener.add(snapshot);
    listener.onCancel = subscription.cancel;
  });

  bool get _canRun => !_closed && _foreground && _online && !_blocked;

  void setForeground(bool value) {
    if (_foreground == value) return;
    _foreground = value;
    _updateAvailability();
  }

  void setOnline(bool value) {
    if (_online == value) return;
    _online = value;
    _publish();
    _updateAvailability();
  }

  void _updateAvailability() {
    _timer?.cancel();
    if (_canRun) {
      _pollDue = true;
      unawaited(_drain());
    } else {
      _cancelReadWork();
    }
  }

  void _cancelReadWork() {
    _request?.cancel();
    while (_details.isNotEmpty) {
      _details.removeFirst().result.completeError(
        const AppFailure(FailureKind.cancelled),
      );
    }
  }

  void refresh({bool history = false, bool more = false}) {
    _blocked = false;
    if (history) {
      if (more && _historyPages < 100000) _historyPages++;
      _historyDue = true;
    } else {
      if (more && _activePages < 100000) _activePages++;
      _pollDue = true;
    }
    _timer?.cancel();
    unawaited(_drain());
  }

  Future<RestaurantOrder> refreshDetails(RestaurantOrder order) {
    if (!_canRun) {
      return Future.error(
        AppFailure(
          _online ? FailureKind.cancelled : FailureKind.networkUnavailable,
        ),
      );
    }
    final read = _DetailRead(order);
    _details.add(read);
    unawaited(_drain());
    return read.result.future;
  }

  void acceptMutation(RestaurantOrder order) {
    if (_closed || !_canStore(order)) return;
    _save(order, notify: false, notices: []);
    if (order.status.active) _active[order.id] = _known[order.id]!;
    _publish();
  }

  void dispose() {
    _closed = true;
    _timer?.cancel();
    _cancelReadWork();
    unawaited(_events.close());
  }

  Future<void> _drain() async {
    if (_running || !_canRun) return;
    _running = true;
    try {
      while (_canRun) {
        if (_details.isEmpty && !_historyDue && !_pollDue) break;
        final token = _request = CancelToken();
        if (_details.isNotEmpty) {
          await _readDetails(_details.removeFirst(), token);
        } else if (_historyDue) {
          _historyDue = false;
          await _loadHistory(token);
        } else {
          _pollDue = false;
          await _poll(token);
        }
      }
    } finally {
      _request = null;
      _running = false;
      if (_canRun) {
        _timer?.cancel();
        _timer = Timer(Duration(seconds: 3 << min(_failures, 3)), () {
          _pollDue = true;
          unawaited(_drain());
        });
      }
    }
  }

  bool _current(CancelToken token) => _canRun && !token.isCancelled;

  Future<void> _poll(CancelToken token) async {
    final start = _clock().toUtc();
    final returned = <int, RestaurantOrder>{};
    final notices = <OrderNotice>[];
    try {
      var more = true;
      for (var page = 1; more && page <= _activePages; page++) {
        final response = await repository.list(OrderFilter.active, page, token);
        if (!_current(token)) return;
        for (final order in response.orders) {
          returned.putIfAbsent(order.id, () => order);
        }
        more = response.hasMore;
      }
      for (final value in _sort(returned.values).reversed) {
        _save(value, notify: _baseline != null, notices: notices);
      }
      _baseline ??= start;
      _missing.removeAll(returned.keys);
      _missing.addAll(_active.keys.where((id) => !returned.containsKey(id)));
      _active
        ..clear()
        ..addEntries(
          returned.keys
              .where((id) => _known[id]?.status.active == true)
              .map((id) => MapEntry(id, _known[id]!)),
        );
      _activeHasMore = more;
      _hasActive = true;
      _activeError = null;
      _publish(notices);
      final reconciledNotices = <OrderNotice>[];
      var reconciliationFailed = false;
      for (final id in _missing.take(2).toList()) {
        final previous = _known[id];
        if (previous == null || !previous.status.active) {
          _missing.remove(id);
          continue;
        }
        try {
          final order = await repository.details(previous, token);
          if (!_current(token)) return;
          _save(order, notify: true, notices: reconciledNotices);
          _missing.remove(id);
          if (!more && _known[id]?.status.active == true) {
            _active[id] = _known[id]!;
          }
        } on AppFailure catch (error) {
          if (!_current(token)) return;
          if (error.kind == FailureKind.notFound ||
              error.kind == FailureKind.forbidden) {
            _forget(id);
          } else {
            _missing
              ..remove(id)
              ..add(id);
            reconciliationFailed = true;
          }
        }
      }
      _failures = reconciliationFailed ? _failures + 1 : 0;
      _publish(reconciledNotices);
    } on AppFailure catch (error) {
      if (!_current(token)) return;
      _failures++;
      _activeError = error;
      _blocked =
          error.kind == FailureKind.forbidden ||
          error.kind == FailureKind.unauthorized ||
          error.kind == FailureKind.networkDisabled;
      _publish();
      if (_blocked) _cancelReadWork();
    }
  }

  Future<void> _loadHistory(CancelToken token) async {
    final notices = <OrderNotice>[];
    final returned = <int, RestaurantOrder>{};
    try {
      var more = true;
      for (var page = 1; more && page <= _historyPages; page++) {
        final response = await repository.list(OrderFilter.all, page, token);
        if (!_current(token)) return;
        for (final order in response.orders) {
          returned.putIfAbsent(order.id, () => order);
        }
        more = response.hasMore;
      }
      for (final order in returned.values) {
        final wasActive = _known[order.id]?.status.active == true;
        _save(order, notify: _baseline != null && wasActive, notices: notices);
      }
      _historyHasMore = more;
      _hasHistory = true;
      _historyError = null;
      _publish(notices);
    } on AppFailure catch (error) {
      if (!_current(token)) return;
      _historyError = error;
      _publish();
    }
  }

  Future<void> _readDetails(_DetailRead read, CancelToken token) async {
    try {
      final order = await repository.details(read.order, token);
      if (!_current(token)) throw const AppFailure(FailureKind.cancelled);
      final notices = <OrderNotice>[];
      _save(
        order,
        notify: _baseline != null && _known.containsKey(order.id),
        notices: notices,
      );
      if (_hasActive && _known[order.id]?.status.active == true) {
        _active[order.id] = _known[order.id]!;
      }
      _publish(notices);
      read.result.complete(_known[order.id] ?? order);
    } on AppFailure catch (error) {
      if (_current(token) &&
          (error.kind == FailureKind.notFound ||
              error.kind == FailureKind.forbidden)) {
        _forget(read.order.id);
        _publish();
      }
      read.result.completeError(error);
    }
  }

  bool _canStore(RestaurantOrder order) =>
      repository.role == StaffRole.chef || order.creator == repository.staffId;

  void _save(
    RestaurantOrder order, {
    required bool notify,
    required List<OrderNotice> notices,
  }) {
    if (!_canStore(order)) return;
    final previous = _known[order.id];
    if (previous != null && previous.revision >= order.revision) return;
    final newest = _newestCreated;
    final advances =
        newest == null ||
        order.createdAt.isAfter(newest) ||
        (order.createdAt == newest && order.id > _newestId);
    if (advances) {
      _newestCreated = order.createdAt;
      _newestId = order.id;
    }
    if (notify) {
      final kind = _noticeFor(
        order,
        previous,
        advances && (newest != null || order.createdAt.isAfter(_baseline!)),
      );
      if (kind != null) notices.add((order: order, kind: kind));
    }
    _known[order.id] = order;
    if (order.status.active) {
      if (_active.containsKey(order.id)) _active[order.id] = order;
    } else {
      _active.remove(order.id);
      _missing.remove(order.id);
      _history[order.id] = order;
    }
  }

  OrderNoticeKind? _noticeFor(
    RestaurantOrder order,
    RestaurantOrder? previous,
    bool advances,
  ) {
    if (previous?.status == order.status) return null;
    return switch ((repository.role, order.status)) {
      (StaffRole.chef, OrderStatus.newOrder)
          when previous == null && advances =>
        OrderNoticeKind.newOrder,
      (StaffRole.chef, OrderStatus.cancelled)
          when previous?.status.active == true =>
        OrderNoticeKind.cancelled,
      (_, OrderStatus.preparing)
          when previous?.status == OrderStatus.newOrder =>
        OrderNoticeKind.preparing,
      (StaffRole.orderTaker, OrderStatus.ready)
          when previous?.status.active == true =>
        OrderNoticeKind.ready,
      (StaffRole.orderTaker, OrderStatus.rejected)
          when previous?.status.active == true =>
        OrderNoticeKind.rejected,
      _ => null,
    };
  }

  void _forget(int id) {
    _known.remove(id);
    _active.remove(id);
    _history.remove(id);
    _missing.remove(id);
  }

  void _publish([List<OrderNotice> notices = const []]) {
    if (_closed) return;
    const offline = AppFailure(FailureKind.networkUnavailable);
    snapshot = OrderSyncState(
      active: _online && _hasActive ? _sort(_active.values) : null,
      history: _online && _hasHistory ? _sort(_history.values) : null,
      activeHasMore: _activeHasMore || _missing.isNotEmpty,
      historyHasMore: _historyHasMore,
      activeError: _online ? _activeError : offline,
      historyError: _online ? _historyError : offline,
      ordersById: _online && !_blocked ? Map.unmodifiable(_known) : const {},
      notices: List.unmodifiable(notices),
    );
    _events.add(snapshot);
  }

  List<RestaurantOrder> _sort(Iterable<RestaurantOrder> values) =>
      List.unmodifiable(
        values.toList()..sort((a, b) {
          final date = b.createdAt.compareTo(a.createdAt);
          return date == 0 ? b.id.compareTo(a.id) : date;
        }),
      );
}

final class _DetailRead {
  _DetailRead(this.order);
  final RestaurantOrder order;
  final result = Completer<RestaurantOrder>();
}
