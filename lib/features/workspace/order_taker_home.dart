import 'package:material_ui/material_ui.dart';

import '../../core/session/session_state.dart';
import '../../design/prototype_theme.dart';

class OrderTakerHome extends StatelessWidget {
  const OrderTakerHome({
    super.key,
    required this.displayName,
    required this.role,
    required this.localDate,
  });

  final String? displayName;
  final StaffRole role;
  final DateTime localDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final brand = BrandColors.of(context);
    final name = displayName?.trim() ?? '';
    final firstName = name.split(RegExp(r'[\s\u0085]+')).first;
    final initial = firstName.characters.firstOrNull;
    final greeting = initial == null
        ? 'Welcome!'
        : 'Welcome, ${initial.toUpperCase()}${firstName.substring(initial.length)}!';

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
              const _NewOrderCard(),
              const SizedBox(height: LayoutTokens.large),
              Semantics(
                header: true,
                child: Text('Active orders', style: theme.textTheme.titleLarge),
              ),
              const SizedBox(height: LayoutTokens.small),
              _OrderMetrics(brand: brand),
              const SizedBox(height: LayoutTokens.medium),
              const _UnavailableOrderService(),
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
  const _NewOrderCard();

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final theme = Theme.of(context);
    return DecoratedBox(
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
                    child: Icon(Icons.post_add_rounded, color: brand.onAccent),
                  ),
                ),
                const SizedBox(width: LayoutTokens.small),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Start an order', style: theme.textTheme.titleLarge),
                      Text(
                        'New orders require the order service.',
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
                onPressed: null,
                icon: const Icon(Icons.add),
                label: const Text('New Order'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderMetrics extends StatelessWidget {
  const _OrderMetrics({required this.brand});

  final BrandColors brand;

  @override
  Widget build(BuildContext context) {
    final metrics = [
      (
        label: 'New orders',
        icon: Icons.receipt_long_outlined,
        color: brand.accent,
      ),
      (
        label: 'Preparing orders',
        icon: Icons.soup_kitchen_outlined,
        color: brand.warning,
      ),
      (
        label: 'Ready orders',
        icon: Icons.check_circle_outline,
        color: brand.success,
      ),
      (
        label: 'Total active orders',
        icon: Icons.layers_outlined,
        color: brand.mutedInk,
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
                child: WorkspaceMetricCard(
                  label: metric.label,
                  icon: metric.icon,
                  color: metric.color,
                  count: null,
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
