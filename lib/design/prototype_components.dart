import 'package:material_ui/material_ui.dart';

import 'prototype_theme.dart';

class PrototypeCard extends StatelessWidget {
  const PrototypeCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: brand.card,
        border: Border.all(color: brand.border),
        borderRadius: BorderRadius.circular(LayoutTokens.cardRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(LayoutTokens.large),
        child: child,
      ),
    );
  }
}

enum StatusTone { success, warning, error }

class PrototypeStatus extends StatelessWidget {
  const PrototypeStatus({super.key, required this.label, required this.tone});

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final (color, icon) = switch (tone) {
      StatusTone.success => (brand.success, Icons.check_circle_outline),
      StatusTone.warning => (brand.warning, Icons.info_outline),
      StatusTone.error => (brand.error, Icons.error_outline),
    };

    return Chip(
      avatar: Icon(icon, color: color, size: 16),
      label: Text(label, style: TextStyle(color: color)),
      backgroundColor: brand.card,
      side: BorderSide(color: color.withValues(alpha: 0.45)),
    );
  }
}

class PrototypeState extends StatelessWidget {
  const PrototypeState.empty({
    super.key,
    required this.title,
    required this.detail,
    required IconData this.icon,
  }) : action = null,
       isError = false;

  const PrototypeState.loading({super.key, required this.title})
    : detail = null,
      icon = null,
      action = null,
      isError = false;

  const PrototypeState.error({
    super.key,
    required this.title,
    required this.detail,
    required this.action,
  }) : icon = Icons.error_outline,
       isError = true;

  final String title;
  final String? detail;
  final IconData? icon;
  final Widget? action;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Semantics(
      liveRegion: icon == null || isError,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon == null)
            const LinearProgressIndicator()
          else
            Icon(
              icon,
              size: 32,
              color: isError ? colors.error : colors.primary,
            ),
          const SizedBox(height: LayoutTokens.medium),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          if (detail != null) ...[
            const SizedBox(height: LayoutTokens.tight),
            Text(
              detail!,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: LayoutTokens.medium),
            action!,
          ],
        ],
      ),
    );
  }
}

class PrototypeThemeToggle extends StatelessWidget {
  const PrototypeThemeToggle({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return IconButton(
      constraints: const BoxConstraints.tightFor(
        width: LayoutTokens.touchTarget,
        height: LayoutTokens.touchTarget,
      ),
      tooltip: dark ? 'Switch to light theme' : 'Switch to dark theme',
      onPressed: onPressed,
      icon: Icon(dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
    );
  }
}
