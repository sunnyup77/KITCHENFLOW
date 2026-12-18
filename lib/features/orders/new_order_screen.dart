import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/session/connectivity_state.dart';
import '../../core/session/network_link_provider.dart';
import '../../core/session/session_state.dart';
import '../../design/kitchenflow_pulse.dart';
import '../../design/cart_quantity_control.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';
import '../menu/menu_image_widgets.dart';
import '../menu/menu_item.dart';
import '../menu/menu_layout.dart';
import '../menu/menu_repository.dart';
import 'order_cart.dart';
import 'order_repository.dart';
import 'order_sync.dart';

final _orderMenu = FutureProvider.autoDispose<List<MenuItem>>((ref) {
  if (ref.watch(networkLinkProvider).asData?.value == NetworkLink.unavailable) {
    throw const AppFailure(FailureKind.networkUnavailable);
  }
  if (ref.watch(orderRepositoryProvider)?.role != StaffRole.orderTaker) {
    throw const AppFailure(FailureKind.unauthorized);
  }
  final request = CancelToken();
  ref.onDispose(request.cancel);
  return ref.watch(menuRepositoryProvider).list(request);
});

class NewOrderScreen extends ConsumerStatefulWidget {
  const NewOrderScreen({super.key, required this.onOrderPlaced});
  final VoidCallback onOrderPlaced;

  @override
  ConsumerState<NewOrderScreen> createState() => _NewOrderScreenState();
}

class _NewOrderScreenState extends ConsumerState<NewOrderScreen> {
  String _query = '';
  bool _busy = false;
  bool _inCart = false;

  Future<void> _setQuantity(OrderCart cart, MenuItem item, int quantity) async {
    if (_busy || cart.pendingId != null || quantity < 0 || quantity > 99) {
      return;
    }
    final existing = cart.lines.where((line) => line.id == item.id).firstOrNull;
    if (existing == null && cart.lines.length >= 50) {
      _notice('An order can contain up to 50 dishes.');
      return;
    }
    setState(() => _busy = true);
    try {
      await ref
          .read(orderCartProvider.notifier)
          .save(
            cart.withLines([
              for (final line in cart.lines)
                if (line.id != item.id) line,
              if (quantity > 0) cartLine(item, quantity, existing?.notes ?? ''),
            ]),
          );
    } catch (error) {
      if (mounted) _notice(orderMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _notice(String message) =>
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    final saved = ref.watch(orderCartProvider);
    final draft = saved.asData?.value;
    final layout = ref.watch(menuLayoutProvider);
    final menu = ref.watch(_orderMenu);
    return Scaffold(
      appBar: AppBar(title: const Text('New Order')),
      bottomNavigationBar: draft == null || draft.lines.isEmpty
          ? null
          : Material(
              color: Theme.of(context).colorScheme.surfaceContainer,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.all(LayoutTokens.medium),
                child: Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${draft.quantity} selected',
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                            Text(
                              'Est. ${formatMenuPrice(draft.total)}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: LayoutTokens.small),
                    Flexible(
                      child: FilledButton(
                        onPressed: _busy
                            ? null
                            : () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => OrderCartScreen(
                                    onOrderPlaced: widget.onOrderPlaced,
                                  ),
                                ),
                              ),
                        child: Text(
                          draft.pendingId != null
                              ? 'Recover pending order'
                              : 'View cart',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      body: SafeArea(
        child: menu.when(
          skipLoadingOnRefresh: false,
          loading: () =>
              const Center(child: KitchenFlowPulse(message: 'Loading menu')),
          error: (error, _) => OrderMessage(
            title: 'Menu unavailable',
            detail: orderMessage(error),
            retry: () => ref.invalidate(_orderMenu),
          ),
          data: (items) {
            final matches = items
                .where(
                  (item) =>
                      item.active &&
                      item.name.toLowerCase().contains(_query) &&
                      (!_inCart ||
                          (draft?.lines.any((row) => row.id == item.id) ??
                              false)),
                )
                .toList();
            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(LayoutTokens.medium),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: const InputDecoration(
                            labelText: 'Search dishes',
                            prefixIcon: Icon(Icons.search),
                          ),
                          onChanged: (value) => setState(
                            () => _query = value.trim().toLowerCase(),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: layout == MenuLayout.grid
                            ? 'List view'
                            : 'Grid view',
                        onPressed: () => ref
                            .read(menuLayoutProvider.notifier)
                            .select(
                              layout == MenuLayout.grid
                                  ? MenuLayout.list
                                  : MenuLayout.grid,
                            ),
                        icon: Icon(
                          layout == MenuLayout.grid
                              ? Icons.view_list
                              : Icons.grid_view,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh menu',
                        onPressed: () => ref.invalidate(_orderMenu),
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: LayoutTokens.medium,
                    ),
                    child: FilterChip(
                      label: const Text('In cart'),
                      selected: _inCart,
                      onSelected: (value) => setState(() => _inCart = value),
                    ),
                  ),
                ),
                if (saved.hasError)
                  OrderMessage(
                    title: 'Cart unavailable',
                    detail: 'The saved draft could not be opened.',
                    retry: () => ref.invalidate(orderCartProvider),
                  ),
                Expanded(
                  child: matches.isEmpty
                      ? const OrderMessage(
                          title: 'No dishes found',
                          detail: 'Try a different search.',
                        )
                      : layout == MenuLayout.grid
                      ? GridView.builder(
                          padding: const EdgeInsets.all(LayoutTokens.medium),
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 265,
                                mainAxisExtent: 220,
                                crossAxisSpacing: LayoutTokens.small,
                                mainAxisSpacing: LayoutTokens.small,
                              ),
                          itemCount: matches.length,
                          itemBuilder: (context, index) =>
                              _dish(matches[index], draft, true),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(LayoutTokens.medium),
                          itemCount: matches.length,
                          itemBuilder: (context, index) =>
                              _dish(matches[index], draft, false),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _dish(MenuItem item, OrderCart? draft, bool grid) {
    final count =
        draft?.lines
            .where((line) => line.id == item.id)
            .firstOrNull
            ?.quantity ??
        0;
    final controls = CartQuantityControl(
      quantity: count,
      itemName: item.name,
      enabled: draft != null && draft.pendingId == null && !_busy,
      onChanged: (quantity) {
        if (draft != null) _setQuantity(draft, item, quantity);
      },
    );
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        Text(formatMenuPrice(item.pricePaise)),
      ],
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: grid
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: MenuCover(item.id)),
                Padding(
                  padding: const EdgeInsets.all(LayoutTokens.tight),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      text,
                      Align(alignment: Alignment.centerRight, child: controls),
                    ],
                  ),
                ),
              ],
            )
          : ListTile(
              leading: SizedBox.square(
                dimension: 52,
                child: MenuCover(item.id),
              ),
              title: text,
              trailing: controls,
            ),
    );
  }
}

class OrderCartScreen extends ConsumerStatefulWidget {
  const OrderCartScreen({super.key, required this.onOrderPlaced});
  final VoidCallback onOrderPlaced;
  @override
  ConsumerState<OrderCartScreen> createState() => _OrderCartScreenState();
}

class _OrderCartScreenState extends ConsumerState<OrderCartScreen> {
  bool _working = false;
  String? _message;
  RestaurantOrder? _receipt;

  Future<void> _perform(Future<void> Function() operation) async {
    if (_working) return;
    setState(() {
      _working = true;
      _message = null;
    });
    try {
      await operation();
    } catch (failure) {
      if (mounted) setState(() => _message = orderMessage(failure));
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _save(OrderCart cart) =>
      _perform(() => ref.read(orderCartProvider.notifier).save(cart));

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear this cart?'),
        content: const Text(
          'This removes all dishes and notes from this draft.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Keep draft'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear cart'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) _save(const OrderCart());
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(orderCartProvider).asData?.value;
    final repository = ref.watch(orderRepositoryProvider);
    final canSubmit = repository?.canCreate ?? false;
    final offline =
        ref.watch(networkLinkProvider).asData?.value == NetworkLink.unavailable;
    final pending = draft?.pendingId != null;
    final receipt = repository == null || offline ? null : _receipt;
    return PopScope(
      canPop: !_working,
      child: Scaffold(
        appBar: AppBar(
          title: Text(receipt == null ? 'Review order' : 'Order received'),
          actions: [
            if (receipt == null && draft != null && !pending)
              IconButton(
                tooltip: 'Clear cart',
                onPressed: _working || draft.lines.isEmpty ? null : _clear,
                icon: const Icon(Icons.delete_outline),
              ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.all(LayoutTokens.medium),
                children: [
                  if (receipt != null) ...[
                    Text(
                      'Order #${receipt.id}',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    Text(receipt.status.label),
                    if (receipt.serviceLabel case final label?) Text(label),
                    if (receipt.total case final total?)
                      Text(formatMenuPrice(total)),
                    const SizedBox(height: LayoutTokens.medium),
                    FilledButton(
                      onPressed: () {
                        Navigator.of(context)
                            .popUntil((route) => route.isFirst);
                        widget.onOrderPlaced();
                      },
                      child: const Text('View orders'),
                    ),
                  ] else if (draft != null) ...[
                    if (pending)
                      const Text(
                        'An earlier submission may have reached the kitchen. Recover it with the same saved details.',
                      ),
                    for (final line in draft.lines)
                      Card(
                        child: ListTile(
                          leading: SizedBox.square(
                            dimension: 48,
                            child: MenuCover(line.id),
                          ),
                          title: Text('${line.quantity} × ${line.name}'),
                          subtitle: Text(
                            [
                              formatMenuPrice(line.quantity * line.price),
                              if (line.notes.isNotEmpty) line.notes,
                            ].join('\n'),
                          ),
                          onTap: pending || _working
                              ? null
                              : () async {
                                  final next = await showDialog<CartLine>(
                                    context: context,
                                    builder: (_) => _LineDialog(line: line),
                                  );
                                  if (next != null && mounted) {
                                    _save(
                                      draft.withLines([
                                        for (final row in draft.lines)
                                          row.id == line.id ? next : row,
                                      ]),
                                    );
                                  }
                                },
                          trailing: IconButton(
                            tooltip: 'Remove ${line.name}',
                            onPressed: pending || _working
                                ? null
                                : () => _save(
                                    draft.withLines(
                                      draft.lines
                                          .where((row) => row.id != line.id)
                                          .toList(),
                                    ),
                                  ),
                            icon: const Icon(Icons.remove_circle_outline),
                          ),
                        ),
                      ),
                    ListTile(
                      title: const Text('Table or takeaway and notes'),
                      subtitle: Text(
                        draft.reference.isEmpty
                            ? 'Add service details'
                            : draft.overallNotes,
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: pending || _working
                          ? null
                          : () async {
                              final updated = await showDialog<OrderCart>(
                                context: context,
                                builder: (_) => _OrderNotesDialog(cart: draft),
                              );
                              if (updated != null && mounted) _save(updated);
                            },
                    ),
                    ListTile(
                      title: const Text('Estimated subtotal and total'),
                      trailing: Text(formatMenuPrice(draft.total)),
                    ),
                    if (_message case final message?) Text(message),
                    if (!canSubmit)
                      const Text(
                        'Order submission is unavailable in this build.',
                      ),
                    if (offline)
                      const Text(
                        'You’re offline. The draft stays on this device.',
                      ),
                    if (_working)
                      const Center(
                        child: KitchenFlowPulse(message: 'Saving order'),
                      ),
                    FilledButton(
                      onPressed:
                          !canSubmit ||
                              offline ||
                              _working ||
                              draft.lines.isEmpty
                          ? null
                          : () => _perform(() async {
                              final order = await ref
                                  .read(orderCartProvider.notifier)
                                  .submit();
                              if (mounted) {
                                ref
                                    .read(orderSyncProvider)
                                    ?.acceptMutation(order);
                                setState(() => _receipt = order);
                              }
                            }),
                      child: Text(pending ? 'Recover order' : 'Submit order'),
                    ),
                  ] else
                    const Text('The cart is unavailable.'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LineDialog extends StatefulWidget {
  const _LineDialog({required this.line});
  final CartLine line;
  @override
  State<_LineDialog> createState() => _LineDialogState();
}

class _LineDialogState extends State<_LineDialog> {
  final _form = GlobalKey<FormState>();
  late int _quantity = widget.line.quantity;
  late String _notes = widget.line.notes;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.line.name),
    content: Form(
      key: _form,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              initialValue: '$_quantity',
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Quantity'),
              validator: (text) {
                final value = int.tryParse(text ?? '');
                return value == null || value < 1 || value > 99
                    ? 'Enter 1–99.'
                    : null;
              },
              onSaved: (value) => _quantity = int.parse(value!),
            ),
            TextFormField(
              initialValue: _notes,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Item notes'),
              validator: (value) =>
                  utf8.encode(value?.trim() ?? '').length > 250
                  ? 'Use at most 250 UTF-8 bytes.'
                  : null,
              onSaved: (value) => _notes = value?.trim() ?? '',
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          if (!_form.currentState!.validate()) return;
          _form.currentState!.save();
          final line = widget.line;
          Navigator.pop(context, (
            id: line.id,
            name: line.name,
            price: line.price,
            quantity: _quantity,
            notes: _notes,
          ));
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class _OrderNotesDialog extends StatefulWidget {
  const _OrderNotesDialog({required this.cart});
  final OrderCart cart;
  @override
  State<_OrderNotesDialog> createState() => _OrderNotesDialogState();
}

class _OrderNotesDialogState extends State<_OrderNotesDialog> {
  late OrderService _service = widget.cart.service;
  late String _reference = widget.cart.reference;
  late String _notes = widget.cart.notes;
  String? _failure;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Service details'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          DropdownButtonFormField<OrderService>(
            initialValue: _service,
            decoration: const InputDecoration(labelText: 'Order type'),
            items: const [
              DropdownMenuItem(value: OrderService.table, child: Text('Table')),
              DropdownMenuItem(
                value: OrderService.takeaway,
                child: Text('Takeaway'),
              ),
            ],
            onChanged: (value) => setState(() => _service = value!),
          ),
          TextFormField(
            initialValue: _reference,
            decoration: InputDecoration(
              labelText: _service == OrderService.table
                  ? 'Table number'
                  : 'Takeaway reference',
            ),
            onChanged: (value) => _reference = value,
          ),
          TextFormField(
            initialValue: _notes,
            decoration: const InputDecoration(labelText: 'Order notes'),
            minLines: 2,
            maxLines: 4,
            onChanged: (value) => _notes = value,
          ),
          if (_failure case final failure?) Text(failure),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () {
          final cart = OrderCart(
            lines: widget.cart.lines,
            service: _service,
            reference: _reference.trim(),
            notes: _notes.trim(),
          );
          if (cart.reference.contains(RegExp(r'[\r\n]')) ||
              utf8.encode(cart.overallNotes).length > 500) {
            setState(
              () => _failure = 'Use a single-line reference and at most 500 UTF-8 bytes combined.',
            );
            return;
          }
          Navigator.pop(context, cart);
        },
        child: const Text('Save'),
      ),
    ],
  );
}

String orderMessage(Object failure) => switch (failure) {
  OrderCartIssue(:final message) => message,
  AppFailure(kind: FailureKind.storage) =>
    'The device could not save or open the order draft.',
  AppFailure(:final userMessage) =>
    userMessage ?? 'The operation was interrupted.',
  _ => 'Something went wrong. Try again.',
};

class OrderMessage extends StatelessWidget {
  const OrderMessage({
    super.key,
    required this.title,
    required this.detail,
    this.retry,
  });
  final String title;
  final String detail;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(LayoutTokens.medium),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PrototypeState.empty(
            title: title,
            detail: detail,
            icon: Icons.restaurant_menu,
          ),
          if (retry case final action?)
            TextButton(onPressed: action, child: const Text('Try again')),
        ],
      ),
    ),
  );
}
