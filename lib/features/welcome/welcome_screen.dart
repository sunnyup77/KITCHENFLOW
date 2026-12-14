import 'package:material_ui/material_ui.dart';

import '../../app/router/prototype_route.dart';
import '../../design/brand_panel.dart';
import '../../design/prototype_theme.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            final isWide = viewport.maxWidth >= 840;
            final padding = EdgeInsets.all(
              isWide ? LayoutTokens.touchTarget : LayoutTokens.large,
            );
            final minHeight = (viewport.maxHeight - padding.vertical).clamp(
              0.0,
              double.infinity,
            );

            return SingleChildScrollView(
              padding: padding,
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1080),
                    child: isWide
                        ? const Row(
                            children: [
                              Expanded(child: _WelcomeCopy(isWide: true)),
                              SizedBox(width: 64),
                              Expanded(child: BrandPanel()),
                            ],
                          )
                        : const Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(width: 208, child: BrandPanel()),
                              SizedBox(height: 32),
                              _WelcomeCopy(isWide: false),
                            ],
                          ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _WelcomeCopy extends StatelessWidget {
  const _WelcomeCopy({required this.isWide});

  final bool isWide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final textAlign = isWide ? TextAlign.start : TextAlign.center;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: isWide
          ? CrossAxisAlignment.start
          : CrossAxisAlignment.center,
      children: [
        Semantics(
          header: true,
          child: Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'Kitchen'),
                TextSpan(
                  text: 'Flow',
                  style: TextStyle(color: colors.primary),
                ),
              ],
            ),
            textAlign: textAlign,
            style: theme.textTheme.displayLarge?.copyWith(
              fontSize: isWide ? 74 : 48,
              fontWeight: FontWeight.w800,
              letterSpacing: isWide ? -4 : -2.5,
              height: 1.04,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(
          'Smart Orders. Smooth Kitchens.',
          textAlign: textAlign,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
            height: 1.3,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'A shared workspace for restaurant teams.',
          textAlign: textAlign,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 28),
        Wrap(
          alignment: isWide ? WrapAlignment.start : WrapAlignment.center,
          spacing: LayoutTokens.tight,
          runSpacing: LayoutTokens.tight,
          children: [
            FilledButton.icon(
              onPressed: () => PrototypeRoute.signIn.open(context),
              icon: const Icon(Icons.arrow_forward, size: 18),
              iconAlignment: IconAlignment.end,
              label: const Text('Get Started'),
            ),
            TextButton(
              onPressed: () => _showAbout(context),
              child: const Text('About this prototype'),
            ),
          ],
        ),
      ],
    );
  }
}

void _showAbout(BuildContext context) {
  showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('KitchenFlow prototype'),
      content: const Text(
        'Explore the simulated sign-in and try the Order Taker or Chef preview.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}
