import 'package:material_ui/material_ui.dart';

import '../../design/prototype_theme.dart';
import '../menu/menu_image_widgets.dart';
import 'order_repository.dart';

/// Presentation only: rotation and layout changes never initiate order requests.
abstract final class ChefDisplayLayout {
  static bool split(Size size, TextScaler scaler) =>
      size.width >= 800 &&
      size.width > size.height &&
      size.height >= 360 &&
      size.width >= 360 + 300 * scaler.scale(1).clamp(1, 2);
}

class ChefStatusBadge extends StatelessWidget {
  const ChefStatusBadge({super.key, required this.status});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final color = switch (status) {
      OrderStatus.ready || OrderStatus.completed => brand.success,
      OrderStatus.rejected || OrderStatus.cancelled => brand.error,
      _ => brand.warning,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .10),
        border: Border.all(color: color.withValues(alpha: .5)),
        borderRadius: BorderRadius.circular(LayoutTokens.fieldRadius),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class ChefOrderCard extends StatelessWidget {
  const ChefOrderCard({super.key, required this.order, required this.onTap});
  final RestaurantOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _ChefPanel(
    padding: EdgeInsets.zero,
    child: InkWell(
      borderRadius: BorderRadius.circular(LayoutTokens.cardRadius),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                const titleStyle = TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                );
                final title = Text(
                  'Order #${order.id}',
                  style: titleStyle.copyWith(
                    color: BrandColors.of(context).ink,
                  ),
                );
                final badge = ChefStatusBadge(status: order.status);
                final fits =
                    _textWidth(context, 'Order #${order.id}', titleStyle) +
                        _textWidth(
                          context,
                          order.status.label,
                          const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ) +
                        42 <=
                    constraints.maxWidth;
                return fits
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: title),
                          const SizedBox(width: 12),
                          badge,
                        ],
                      )
                    : Wrap(
                        spacing: 12,
                        runSpacing: 8,
                        children: [title, badge],
                      );
              },
            ),
            if (order.serviceLabel case final reference?) ...[
              const SizedBox(height: 6),
              Text(
                reference,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Builder(
                        builder: (_) {
                          final count = order.lines.fold(
                            0,
                            (sum, line) => sum + line.quantity,
                          );
                          return Text(
                            '$count ${count == 1 ? 'item' : 'items'}',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          );
                        },
                      ),
                      Text(
                        _elapsed(order.createdAt),
                        style: TextStyle(
                          fontSize: 16,
                          color: BrandColors.of(context).mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.chevron_right,
                  color: BrandColors.of(context).mutedInk,
                  size: 20,
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  String _elapsed(DateTime created) {
    final minutes = DateTime.now().difference(created).inMinutes;
    if (minutes < 1) return 'Just received';
    if (minutes < 60) return '$minutes min ago';
    return '${minutes ~/ 60} h ${minutes % 60} min ago';
  }
}

class ChefOrderSummary extends StatelessWidget {
  const ChefOrderSummary({
    super.key,
    required this.order,
    required this.timestamps,
  });
  final RestaurantOrder order;
  final String timestamps;

  @override
  Widget build(BuildContext context) {
    // Only remove the recognized reference already displayed above. The source
    // notes and every subsequent line remain intact, including legacy notes.
    final notes = order.serviceLabel == null
        ? order.notes
        : order.notes.split('\n').skip(1).join('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (order.serviceLabel case final reference?) ...[
          Text(
            reference,
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
        ],
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ChefStatusBadge(status: order.status),
        ),
        if (notes.trim().isNotEmpty) ...[
          const SizedBox(height: 16),
          _ChefInstructions(label: 'Preparation notes', notes: notes),
        ],
        if (order.statusNote.isNotEmpty) ...[
          const SizedBox(height: 12),
          _ChefInstructions(label: 'Status note', notes: order.statusNote),
        ],
        const SizedBox(height: 16),
        Text(
          timestamps,
          style: TextStyle(
            fontSize: 16,
            height: 1.5,
            color: BrandColors.of(context).mutedInk,
          ),
        ),
      ],
    );
  }
}

class ChefOrderItems extends StatelessWidget {
  const ChefOrderItems({
    super.key,
    required this.order,
    required this.controller,
    required this.onGallery,
    this.header,
  });
  final RestaurantOrder order;
  final ScrollController controller;
  final ValueChanged<OrderLine>? onGallery;
  final Widget? header;

  @override
  Widget build(BuildContext context) => ListView(
    key: const PageStorageKey('chef-order-items'),
    controller: controller,
    padding: const EdgeInsets.all(16),
    children: [
      ?header,
      if (header != null) const SizedBox(height: 20),
      for (final line in order.lines)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _ChefPanel(
            padding: const EdgeInsets.all(12),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final imageSize = constraints.maxWidth >= 440 ? 104.0 : 88.0;
                final image = SizedBox.square(
                  dimension: imageSize,
                  child: MenuCover(line.menuId),
                );
                final photo = onGallery == null
                    ? image
                    : Semantics(
                        button: true,
                        label: 'View photos of ${line.name}',
                        child: InkWell(
                          onTap: () => onGallery!(line),
                          child: ExcludeSemantics(child: image),
                        ),
                      );
                final name = Text(
                  line.name,
                  style: const TextStyle(
                    fontSize: 28,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                  ),
                );
                const quantityStyle = TextStyle(
                  fontSize: 40,
                  height: 1.1,
                  fontWeight: FontWeight.w900,
                );
                final quantity = Semantics(
                  label: 'Quantity ${line.quantity}',
                  child: ExcludeSemantics(
                    child: Text(
                      '× ${line.quantity}',
                      style: quantityStyle.copyWith(
                        color: BrandColors.of(context).accent,
                      ),
                    ),
                  ),
                );
                final gallery = onGallery == null
                    ? null
                    : IconButton(
                        tooltip: 'View photos of ${line.name}',
                        icon: const Icon(Icons.photo_library_outlined),
                        onPressed: () => onGallery!(line),
                      );
                // Reserve the same two-digit quantity width for every item.
                // Fall back before the dish name becomes a cramped column.
                final quantityWidth = _textWidth(
                  context,
                  '× 99',
                  quantityStyle,
                ).ceilToDouble().clamp(48.0, double.infinity);
                final horizontal =
                    constraints.maxWidth - imageSize - 24 - quantityWidth >=
                    112 * MediaQuery.textScalerOf(context).scale(1);
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (horizontal)
                      Row(
                        key: ValueKey(('chef-item-horizontal', line.menuId)),
                        children: [
                          photo,
                          const SizedBox(width: 12),
                          Expanded(child: name),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: quantityWidth,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [quantity, ?gallery],
                            ),
                          ),
                        ],
                      )
                    else
                      Row(
                        key: ValueKey(('chef-item-stacked', line.menuId)),
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          photo,
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                name,
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 8,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [quantity, ?gallery],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    if (line.notes.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _ChefInstructions(
                        label: 'Item instructions',
                        notes: line.notes,
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
    ],
  );
}

double _textWidth(BuildContext context, String text, TextStyle style) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: DefaultTextStyle.of(context).style.merge(style),
    ),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

class _ChefInstructions extends StatelessWidget {
  const _ChefInstructions({required this.label, required this.notes});
  final String label;
  final String notes;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: BrandColors.of(context).artworkPanel,
      borderRadius: BorderRadius.circular(14),
      border: Border(
        left: BorderSide(color: BrandColors.of(context).accent, width: 4),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: BrandColors.of(context).mutedInk,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          notes,
          style: TextStyle(
            fontSize: 20,
            height: 1.35,
            fontWeight: FontWeight.w600,
            color: BrandColors.of(context).ink,
          ),
        ),
      ],
    ),
  );
}

class _ChefPanel extends StatelessWidget {
  const _ChefPanel({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: BrandColors.of(context).card,
    elevation: 0,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(LayoutTokens.cardRadius),
      side: BorderSide(color: BrandColors.of(context).border),
    ),
    child: Padding(padding: padding, child: child),
  );
}
