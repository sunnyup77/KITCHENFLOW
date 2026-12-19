import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/network/foodsetu_endpoint.dart';
import '../../core/session/connectivity_state.dart';
import '../../core/session/network_link_provider.dart';
import '../../core/session/session_state.dart';
import '../../design/kitchenflow_pulse.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';
import '../../design/swipe_confirm.dart';
import '../menu/manage_menu_images.dart';
import '../menu/menu_image_widgets.dart';
import '../menu/menu_images.dart';
import '../menu/menu_item.dart';
import 'new_order_screen.dart';
import 'chef_order_display.dart';
import 'order_repository.dart';
import 'order_sync.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key, required this.role, this.history = false});

  final StaffRole role;
  final bool history;

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  OrderFilter _filter = OrderFilter.active;
  bool _staffHistory = false;
  String _search = '';

  bool get _historyOnly => widget.history || _staffHistory;
  bool get _needsHistory =>
      _historyOnly ||
      {
        OrderFilter.all,
        OrderFilter.completed,
        OrderFilter.rejected,
        OrderFilter.cancelled,
      }.contains(_filter);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ensureHistory();
    });
  }

  void _ensureHistory() {
    final sync = ref.read(orderSyncProvider);
    if (_needsHistory && sync?.snapshot.history == null) {
      sync?.refresh(history: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sync = ref.watch(orderSyncProvider);
    final state = ref.watch(orderSyncStateProvider).asData?.value;
    final history = _historyOnly;
    final canRead = sync != null;
    final title = widget.history
        ? 'History'
        : widget.role == StaffRole.chef
        ? 'Kitchen'
        : 'Orders';
    final includeActive =
        !history &&
        !{
          OrderFilter.completed,
          OrderFilter.rejected,
          OrderFilter.cancelled,
        }.contains(_filter);
    final records =
        state == null ||
            (includeActive && state.active == null) ||
            (_needsHistory && state.history == null)
        ? null
        : [
            if (includeActive) ...state.active!,
            if (_needsHistory) ...state.history!,
          ];
    final hasMoreActive = includeActive && (state?.activeHasMore ?? false);
    final hasMoreHistory = _needsHistory && (state?.historyHasMore ?? false);
    final failure =
        (includeActive ? state?.activeError : null) ??
        (_needsHistory ? state?.historyError : null);
    final visible = records
        ?.where(
          (order) =>
              (history ||
                  _filter == OrderFilter.all ||
                  _filter == OrderFilter.active ||
                  _filter.wireName == order.status.wire) &&
              (_search.isEmpty ||
                  order.id.toString().contains(_search) ||
                  (order.serviceLabel?.toLowerCase().contains(_search) ??
                      false) ||
                  order.lines.any(
                    (line) => line.name.toLowerCase().contains(_search),
                  )),
        )
        .toList();
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: widget.role == StaffRole.chef ? 1440 : 900,
        ),
        child: ListView(
          padding: const EdgeInsets.all(LayoutTokens.medium),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh orders',
                  onPressed: sync == null
                      ? null
                      : () {
                          if (includeActive) sync.refresh();
                          if (_needsHistory) sync.refresh(history: true);
                        },
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (canRead && widget.role == StaffRole.orderTaker)
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Orders')),
                  ButtonSegment(value: true, label: Text('History')),
                ],
                selected: {_staffHistory},
                onSelectionChanged: (value) {
                  setState(() => _staffHistory = value.single);
                  _ensureHistory();
                },
              ),
            const SizedBox(height: LayoutTokens.small),
            if (canRead)
              TextField(
                onChanged: (value) =>
                    setState(() => _search = value.trim().toLowerCase()),
                decoration: const InputDecoration(
                  labelText: 'Search loaded orders',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            if (canRead && !history)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(
                  vertical: LayoutTokens.small,
                ),
                child: Row(
                  children: [
                    for (final filter in const [
                      OrderFilter.active,
                      OrderFilter.newOrder,
                      OrderFilter.preparing,
                      OrderFilter.ready,
                      OrderFilter.all,
                      OrderFilter.completed,
                      OrderFilter.rejected,
                      OrderFilter.cancelled,
                    ])
                      Padding(
                        padding: const EdgeInsetsDirectional.only(
                          end: LayoutTokens.tight,
                        ),
                        child: ChoiceChip(
                          label: Text(_filterLabel(filter)),
                          selected: _filter == filter,
                          selectedColor: BrandColors.of(context).artworkPanel,
                          onSelected: (_) {
                            if (_filter == filter) return;
                            setState(() => _filter = filter);
                            _ensureHistory();
                          },
                        ),
                      ),
                  ],
                ),
              ),
            if (!canRead)
              const OrderMessage(
                title: 'Order service unavailable',
                detail: 'Order access is disabled in this build.',
              )
            else if (failure case final error?)
              OrderMessage(
                title: 'Orders unavailable',
                detail: orderMessage(error),
              )
            else if (visible == null)
              const Center(child: KitchenFlowPulse(message: 'Loading orders'))
            else ...[
              if (visible.isEmpty)
                OrderMessage(
                  title: (hasMoreActive || hasMoreHistory)
                      ? 'No matching orders on loaded pages'
                      : 'No orders found',
                  detail: (hasMoreActive || hasMoreHistory)
                      ? 'Load more to continue.'
                      : 'Orders matching this view appear here.',
                ),
              if (widget.role == StaffRole.chef)
                LayoutBuilder(
                  builder: (context, constraints) {
                    final scaledWidth =
                        340 *
                        MediaQuery.textScalerOf(context).scale(1).clamp(1, 2);
                    final columns =
                        ((constraints.maxWidth + 16) / (scaledWidth + 16))
                            .floor()
                            .clamp(1, 3);
                    final width =
                        (constraints.maxWidth - (columns - 1) * 16) / columns;
                    return Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        for (final order in visible)
                          SizedBox(
                            width: width,
                            child: ChefOrderCard(
                              key: ValueKey(order.id),
                              order: order,
                              onTap: () => _openOrder(order),
                            ),
                          ),
                      ],
                    );
                  },
                )
              else
                for (final order in visible)
                  _OrderCard(order: order, onTap: () => _openOrder(order)),
              if (hasMoreActive || hasMoreHistory)
                OutlinedButton(
                  onPressed: () {
                    if (hasMoreActive) sync.refresh(more: true);
                    if (hasMoreHistory) {
                      sync.refresh(history: true, more: true);
                    }
                  },
                  child: const Text('Load more orders'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  void _openOrder(RestaurantOrder order) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OrderDetailScreen(initial: order),
      ),
    );
  }
}

String _filterLabel(OrderFilter filter) => switch (filter) {
  OrderFilter.active => 'Active',
  OrderFilter.all => 'All statuses',
  _ => OrderStatus.decode(filter.wireName).label,
};

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});
  final RestaurantOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(['Order #${order.id}', ?order.serviceLabel].join(' · ')),
      subtitle: Text(
        '${order.lines.fold(0, (sum, line) => sum + line.quantity)} items · ${_elapsed(order.createdAt)}',
      ),
      trailing: _OrderBadge(status: order.status),
      onTap: onTap,
    ),
  );
}

class _OrderBadge extends StatelessWidget {
  const _OrderBadge({required this.status});
  final OrderStatus status;
  @override
  Widget build(BuildContext context) => PrototypeStatus(
    label: status.label,
    tone: switch (status) {
      OrderStatus.ready || OrderStatus.completed => StatusTone.success,
      OrderStatus.rejected || OrderStatus.cancelled => StatusTone.error,
      OrderStatus.newOrder || OrderStatus.preparing => StatusTone.warning,
    },
  );
}

String _when(BuildContext context, DateTime value) {
  final local = value.toLocal();
  final format = MaterialLocalizations.of(context);
  return '${format.formatShortDate(local)} ${format.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}

String _elapsed(DateTime created) {
  final minutes = max(0, DateTime.now().difference(created).inMinutes);
  return minutes < 1
      ? 'Just received'
      : minutes < 60
      ? '$minutes min ago'
      : '${minutes ~/ 60} h ${minutes % 60} min ago';
}

class OrderDetailScreen extends ConsumerStatefulWidget {
  const OrderDetailScreen({super.key, required this.initial});
  final RestaurantOrder initial;
  @override
  ConsumerState<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends ConsumerState<OrderDetailScreen> {
  RestaurantOrder? _verified;
  CancelToken? _request;
  Object? _failure;
  bool _pending = false;
  bool _confirming = false;
  final _chefItemsScroll = ScrollController();
  final _chefSummaryScroll = ScrollController();
  final _chefActionsKey = GlobalKey();

  RestaurantOrder? _latest(OrderSyncState? state) {
    final verified = _verified;
    final shared = state?.ordersById[widget.initial.id];
    if (verified != null &&
        shared != null &&
        shared.revision > verified.revision) {
      return shared;
    }
    return verified;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_refresh());
    });
  }

  @override
  void dispose() {
    _request?.cancel();
    _chefItemsScroll.dispose();
    _chefSummaryScroll.dispose();
    super.dispose();
  }

  Future<void> _refresh({OrderStatus? next, String reason = ''}) async {
    final repository = ref.read(orderRepositoryProvider);
    final sync = ref.read(orderSyncProvider);
    final current = _latest(sync?.snapshot);
    if (_pending ||
        repository == null ||
        sync == null ||
        (next != null &&
            (current == null ||
                !current.actions(repository.role).contains(next)))) {
      return;
    }
    if (ref.read(networkLinkProvider).asData?.value ==
        NetworkLink.unavailable) {
      return;
    }
    final request = _request = CancelToken();
    setState(() {
      _pending = true;
      _failure = null;
    });
    try {
      final order = next == null
          ? await sync.refreshDetails(widget.initial)
          : await repository.change(current!, next, reason, request);
      if (mounted && !request.isCancelled) {
        if (next != null) {
          sync.acceptMutation(order);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Order #${order.id} · ${order.status.label}'),
            ),
          );
        }
        setState(() => _verified = order);
      }
    } on AppFailure catch (failure) {
      if (!mounted || request.isCancelled) return;
      setState(() {
        _failure = failure;
        _verified = null;
      });
      if (next != null &&
          !{
            FailureKind.unauthorized,
            FailureKind.forbidden,
          }.contains(failure.kind)) {
        try {
          final current = await sync.refreshDetails(widget.initial);
          if (mounted && !request.isCancelled) {
            setState(() => _verified = current);
          }
        } on AppFailure catch (error) {
          if (mounted && !request.isCancelled) setState(() => _failure = error);
        }
      }
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  Future<void> _confirm(OrderStatus status) async {
    if (_pending || _confirming) return;
    setState(() => _confirming = true);
    try {
      final reason = await showDialog<String>(
        context: context,
        builder: (_) => _TransitionDialog(status: status),
      );
      if (reason != null && mounted) {
        await _refresh(next: status, reason: reason);
      }
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final repository = ref.watch(orderRepositoryProvider);
    final chef = repository?.role == StaffRole.chef;
    final chefGallery =
        repository?.role == StaffRole.chef &&
        ref.watch(menuImagesRepositoryProvider).canRead;
    final offline =
        ref.watch(networkLinkProvider).asData?.value == NetworkLink.unavailable;
    ref.listen(networkLinkProvider, (old, next) {
      if (next.asData?.value == NetworkLink.unavailable) {
        _request?.cancel();
        setState(() => _verified = null);
      } else if (old?.asData?.value == NetworkLink.unavailable) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_refresh());
        });
      }
    });
    final order = _latest(ref.watch(orderSyncStateProvider).asData?.value);
    final failure = _failure;
    final chefActions =
        chef && !offline && repository!.canUpdate && order != null
        ? order.actions(StaffRole.chef)
        : const <OrderStatus>[];
    final split =
        chef &&
        ChefDisplayLayout.split(
          MediaQuery.sizeOf(context),
          MediaQuery.textScalerOf(context),
        );
    final actionArea = chefActions.isEmpty
        ? null
        : SafeArea(
            top: false,
            child: Material(
              key: _chefActionsKey,
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.48,
                ),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 688),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_pending)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 12),
                              child: KitchenFlowPulse(
                                message: 'Updating order',
                                compact: true,
                              ),
                            ),
                          for (final action in chefActions) ...[
                            SwipeConfirm(
                              key: ValueKey((order!.id, action)),
                              label: switch (action) {
                                OrderStatus.preparing =>
                                  'Swipe to start preparing',
                                OrderStatus.ready => 'Swipe to mark ready',
                                _ => 'Swipe to reject order',
                              },
                              color: action == OrderStatus.rejected
                                  ? BrandColors.of(context).error
                                  : BrandColors.of(context).success,
                              enabled: !_pending && !_confirming,
                              showAlternative: false,
                              onConfirmed: () => action == OrderStatus.rejected
                                  ? _confirm(action)
                                  : _refresh(next: action),
                              onAccessibleConfirm: () => _confirm(action),
                            ),
                            if (action != chefActions.last)
                              const SizedBox(height: 16),
                          ],
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: PopupMenuButton<OrderStatus>(
                              tooltip: 'Confirm without swiping',
                              enabled: !_pending && !_confirming,
                              onSelected: _confirm,
                              itemBuilder: (_) => [
                                for (final action in chefActions)
                                  PopupMenuItem(
                                    value: action,
                                    child: Text(_actionLabel(action)),
                                  ),
                              ],
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  vertical: 14,
                                  horizontal: 8,
                                ),
                                child: Text('Confirm without swiping'),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
    final summary = order == null
        ? null
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ChefOrderSummary(
                order: order,
                timestamps:
                    'Placed ${_when(context, order.createdAt)}\nLast updated ${_when(context, order.updatedAt)}',
              ),
              if (failure != null) ...[
                const SizedBox(height: 12),
                Text(orderMessage(failure)),
              ],
            ],
          );
    return Scaffold(
      bottomNavigationBar: split ? null : actionArea,
      appBar: AppBar(
        title: Text('Order #${widget.initial.id}'),
        actions: [
          IconButton(
            tooltip: 'Refresh order',
            onPressed: offline || _pending ? null : () => _refresh(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: offline || repository == null
            ? OrderMessage(
                title: 'Order unavailable',
                detail: offline ? 'You’re offline.' : 'Sign in to continue.',
              )
            : order == null
            ? failure == null || _pending
                  ? const Center(
                      child: KitchenFlowPulse(message: 'Loading order'),
                    )
                  : OrderMessage(
                      title: 'Order unavailable',
                      detail: orderMessage(failure),
                      retry: _refresh,
                    )
            : chef
            ? split
                  ? Row(
                      key: const ValueKey('chef-split-details'),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: (MediaQuery.sizeOf(context).width * .4).clamp(
                            320,
                            460,
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: SingleChildScrollView(
                                  controller: _chefSummaryScroll,
                                  padding: const EdgeInsets.all(16),
                                  child: summary,
                                ),
                              ),
                              ?actionArea,
                            ],
                          ),
                        ),
                        VerticalDivider(
                          width: 1,
                          color: BrandColors.of(context).border,
                        ),
                        Expanded(
                          child: ChefOrderItems(
                            order: order,
                            controller: _chefItemsScroll,
                            onGallery: chefGallery ? _openGallery : null,
                          ),
                        ),
                      ],
                    )
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 800),
                        child: ChefOrderItems(
                          order: order,
                          controller: _chefItemsScroll,
                          onGallery: chefGallery ? _openGallery : null,
                          header: summary,
                        ),
                      ),
                    )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    padding: const EdgeInsets.all(LayoutTokens.medium),
                    children: [
                      Wrap(
                        spacing: LayoutTokens.small,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _OrderBadge(status: order.status),
                          if (order.serviceLabel case final label?)
                            Text(
                              label,
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                        ],
                      ),
                      Text('Placed ${_when(context, order.createdAt)}'),
                      Text('Last updated ${_when(context, order.updatedAt)}'),
                      if (order.notes.isNotEmpty) ...[
                        const SizedBox(height: LayoutTokens.small),
                        Text(order.notes),
                      ],
                      if (order.statusNote.isNotEmpty) Text(order.statusNote),
                      const SizedBox(height: LayoutTokens.small),
                      for (final line in order.lines)
                        Card(
                          child: ListTile(
                            leading: SizedBox.square(
                              dimension: 48,
                              child: MenuCover(line.menuId),
                            ),
                            title: Text('${line.quantity} × ${line.name}'),
                            subtitle: line.notes.isEmpty
                                ? null
                                : Text(line.notes),
                            trailing: line.price == null
                                ? null
                                : Text(
                                    formatMenuPrice(
                                      line.quantity * line.price!,
                                    ),
                                  ),
                          ),
                        ),
                      if (order.total case final total?)
                        ListTile(
                          title: const Text('Total'),
                          trailing: Text(formatMenuPrice(total)),
                        ),
                      if (failure != null) Text(orderMessage(failure)),
                      if (_pending && !chef)
                        const Center(
                          child: KitchenFlowPulse(message: 'Updating order'),
                        ),
                      if (repository.canUpdate && !chef)
                        Wrap(
                          spacing: LayoutTokens.small,
                          runSpacing: LayoutTokens.tight,
                          children: [
                            for (final action in order.actions(repository.role))
                              FilledButton(
                                onPressed: _pending || _confirming
                                    ? null
                                    : () => _confirm(action),
                                child: Text(_actionLabel(action)),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  void _openGallery(OrderLine line) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ManageMenuImages(menuId: line.menuId, name: line.name),
      ),
    );
  }
}

String _actionLabel(OrderStatus status) => switch (status) {
  OrderStatus.preparing => 'Start preparing',
  OrderStatus.ready => 'Mark ready',
  OrderStatus.completed => 'Complete order',
  OrderStatus.rejected => 'Reject order',
  OrderStatus.cancelled => 'Cancel order',
  _ => status.label,
};

class _TransitionDialog extends StatefulWidget {
  const _TransitionDialog({required this.status});
  final OrderStatus status;
  @override
  State<_TransitionDialog> createState() => _TransitionDialogState();
}

class _TransitionDialogState extends State<_TransitionDialog> {
  final _controller = TextEditingController();
  String _reason = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Row(
      children: [
        Expanded(child: Text(_actionLabel(widget.status))),
        if (widget.status == OrderStatus.rejected)
          IconButton(
            tooltip: 'Close rejection dialog',
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
      ],
    ),
    content: widget.status.needsReason
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.status == OrderStatus.rejected) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final reason in const [
                      'Item unavailable',
                      'Ingredients unavailable',
                      'Kitchen overloaded',
                      'Order details unclear',
                      'Unable to prepare',
                    ])
                      ChoiceChip(
                        label: Text(reason),
                        selected: _reason == reason,
                        onSelected: (_) {
                          _controller.value = TextEditingValue(
                            text: reason,
                            selection: TextSelection.collapsed(
                              offset: reason.length,
                            ),
                          );
                          setState(() => _reason = reason);
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _controller,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Reason',
                  helperText: 'Up to 250 UTF-8 bytes',
                  errorText: utf8.encode(_reason).length > 250
                      ? 'Use at most 250 UTF-8 bytes.'
                      : null,
                ),
                onChanged: (value) => setState(() => _reason = value.trim()),
              ),
            ],
          )
        : null,
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Go back'),
      ),
      FilledButton(
        onPressed:
            widget.status.needsReason &&
                (_reason.isEmpty || utf8.encode(_reason).length > 250)
            ? null
            : () => Navigator.pop(context, _reason),
        child: const Text('Confirm'),
      ),
    ],
  );
}
