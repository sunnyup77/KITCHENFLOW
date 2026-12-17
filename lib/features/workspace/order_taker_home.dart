import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session/session_state.dart';
import '../../design/prototype_theme.dart';
import '../orders/order_repository.dart';
import '../orders/order_sync.dart';
import '../orders/orders_screen.dart';

class OrderTakerHome extends ConsumerWidget {
  const OrderTakerHome({
    super.key,
    required this.displayName,
    required this.role,
    required this.localDate,
    this.onNewOrder,
    this.onOrders,
    this.onMenu,
  });

  final String? displayName;
  final StaffRole role;
  final DateTime localDate;
  final VoidCallback? onNewOrder;
  final VoidCallback? onOrders;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final brand = BrandColors.of(context);
    final name = displayName?.trim() ?? '';
    final firstName = name.split(RegExp(r'[\s\u0085]+')).first;
    final initial = firstName.characters.firstOrNull;
    final greeting = initial == null
        ? 'Welcome!'
        : 'Welcome, ${initial.toUpperCase()}${firstName.substring(initial.length)}!';
    final available = ref.watch(orderSyncProvider) != null;
    final feed = ref.watch(orderSyncStateProvider).asData?.value;
    final orders = feed?.activeError == null && !(feed?.activeHasMore ?? false)
        ? feed?.active
        : null;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        LayoutTokens.medium,
        LayoutTokens.large,
        LayoutTokens.medium,
        LayoutTokens.large,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: LayoutTokens.small,
                runSpacing: LayoutTokens.tight,
                children: [
                  Text(
                    MaterialLocalizations.of(context).formatFullDate(localDate),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: brand.mutedInk,
                    ),
                  ),
                  _RoleIndicator(role: role),
                ],
              ),
              const SizedBox(height: LayoutTokens.tight),
              Semantics(
                header: true,
                child: Text(greeting, style: theme.textTheme.headlineMedium),
              ),
              const SizedBox(height: LayoutTokens.large),
              _NewOrderCard(onPressed: onNewOrder),
              const SizedBox(height: LayoutTokens.large),
              Semantics(
                header: true,
                child: Text('Active orders', style: theme.textTheme.titleLarge),
              ),
              const SizedBox(height: LayoutTokens.small),
              _OrderMetrics(
                brand: brand,
                orders: orders,
                onTap: available ? onOrders : null,
              ),
              const SizedBox(height: LayoutTokens.medium),
              if (available) ...[
                Text(
                  feed?.active == null && feed?.activeError == null
                      ? 'Synchronizing orders…'
                      : feed?.activeError == null
                      ? 'Orders are up to date'
                      : 'Synchronization interrupted',
                ),
                for (final order
                    in (feed?.active ?? const <RestaurantOrder>[]).take(3))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Order #${order.id}'),
                    subtitle: Text(order.serviceLabel ?? order.status.label),
                    trailing: Text(order.status.label),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => OrderDetailScreen(initial: order),
                      ),
                    ),
                  ),
                Wrap(
                  spacing: LayoutTokens.small,
                  children: [
                    OutlinedButton.icon(
                      onPressed: onOrders,
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Orders'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onMenu,
                      icon: const Icon(Icons.menu_book_outlined),
                      label: const Text('Menu'),
                    ),
                  ],
                ),
              ],
              if (!available) const _UnavailableOrderService(),
              if (feed?.activeError != null)
                const Text('Order counts are temporarily unavailable.'),
              if (feed?.activeHasMore ?? false)
                const Text('Open Orders to see additional active orders.'),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleIndicator extends StatelessWidget {
  const _RoleIndicator({required this.role});

  final StaffRole role;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: brand.artworkPanel,
        borderRadius: BorderRadius.circular(LayoutTokens.fieldRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: LayoutTokens.small,
          vertical: LayoutTokens.tight,
        ),
        child: Text(
          role.label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: brand.ink, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _NewOrderCard extends StatelessWidget {
  const _NewOrderCard({this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final theme = Theme.of(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        excludeFromSemantics: true,
        onTap: onPressed,
        borderRadius: BorderRadius.circular(LayoutTokens.cardRadius),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: brand.artworkPanel,
            border: Border.all(color: brand.border),
            borderRadius: BorderRadius.circular(LayoutTokens.cardRadius),
          ),
          child: Padding(
            padding: const EdgeInsets.all(LayoutTokens.medium),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: brand.accent,
                        borderRadius: BorderRadius.circular(
                          LayoutTokens.fieldRadius,
                        ),
                      ),
                      child: SizedBox.square(
                        dimension: LayoutTokens.touchTarget,
                        child: Icon(
                          Icons.post_add_rounded,
                          color: brand.onAccent,
                        ),
                      ),
                    ),
                    const SizedBox(width: LayoutTokens.small),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Start an order',
                            style: theme.textTheme.titleLarge,
                          ),
                          Text(
                            onPressed == null
                                ? 'New orders require the order service.'
                                : 'Choose dishes and review the order.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: brand.mutedInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: LayoutTokens.small),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onPressed,
                    icon: const Icon(Icons.add),
                    label: const Text('New Order'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderMetrics extends StatelessWidget {
  const _OrderMetrics({required this.brand, required this.orders, this.onTap});

  final BrandColors brand;
  final List<RestaurantOrder>? orders;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final metrics = [
      (
        label: 'New orders',
        icon: Icons.receipt_long_outlined,
        color: brand.accent,
        status: OrderStatus.newOrder,
      ),
      (
        label: 'Preparing orders',
        icon: Icons.soup_kitchen_outlined,
        color: brand.warning,
        status: OrderStatus.preparing,
      ),
      (
        label: 'Ready orders',
        icon: Icons.check_circle_outline,
        color: brand.success,
        status: OrderStatus.ready,
      ),
      (
        label: 'Total active orders',
        icon: Icons.layers_outlined,
        color: brand.mutedInk,
        status: null as OrderStatus?,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final minimumCardWidth =
            136 * (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1, 2);
        final gap = LayoutTokens.small;
        final columns = constraints.maxWidth >= 4 * minimumCardWidth + 3 * gap
            ? 4
            : constraints.maxWidth >= 2 * minimumCardWidth + gap
            ? 2
            : 1;
        final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final metric in metrics)
              SizedBox(
                width: width,
                child: InkWell(
                  onTap: onTap,
                  borderRadius: BorderRadius.circular(LayoutTokens.cardRadius),
                  child: WorkspaceMetricCard(
                    label: metric.label,
                    icon: metric.icon,
                    color: metric.color,
                    count: orders
                        ?.where(
                          (order) =>
                              metric.status == null ||
                              order.status == metric.status,
                        )
                        .length,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class WorkspaceMetricCard extends StatelessWidget {
  const WorkspaceMetricCard({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    required this.count,
  });

  final String label;
  final IconData icon;
  final Color color;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final theme = Theme.of(context);
    final count = this.count;
    final value = count == null
        ? '—'
        : MaterialLocalizations.of(context).formatDecimal(count);
    return Semantics(
      label: label,
      value: count == null ? 'Unavailable' : value,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: brand.card,
          border: Border.all(color: brand.border),
          borderRadius: BorderRadius.circular(LayoutTokens.cardRadius),
        ),
        child: Padding(
          padding: const EdgeInsets.all(LayoutTokens.small),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: LayoutTokens.tight),
              Text(
                value,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: brand.mutedInk,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UnavailableOrderService extends StatelessWidget {
  const _UnavailableOrderService();

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: brand.border),
        borderRadius: BorderRadius.circular(LayoutTokens.fieldRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(LayoutTokens.small),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: brand.warning, size: 21),
            const SizedBox(width: LayoutTokens.small),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Order service unavailable',
                    style: theme.textTheme.titleSmall,
                  ),
                  Text(
                    'Order counts and actions are unavailable in this build.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: brand.mutedInk,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
