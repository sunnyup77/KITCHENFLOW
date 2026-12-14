import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router/prototype_route.dart';
import '../../app/theme_mode_provider.dart';
import '../../design/brand_panel.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';

class AuthFrame extends ConsumerWidget {
  const AuthFrame({
    super.key,
    required this.child,
    this.showBack = true,
    this.backEnabled = true,
  });

  final Widget child;
  final bool showBack;
  final bool backEnabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            final wide = viewport.maxWidth >= 850;
            final padding = EdgeInsets.symmetric(
              horizontal: wide ? LayoutTokens.section : LayoutTokens.medium,
              vertical: LayoutTokens.medium,
            );
            final card = ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 490),
              child: PrototypeCard(child: child),
            );

            return SingleChildScrollView(
              padding: padding,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1070),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          if (showBack) ...[
                            IconButton(
                              tooltip: 'Back',
                              icon: const Icon(Icons.arrow_back),
                              onPressed: backEnabled
                                  ? () => PrototypeRoute.signIn.back(context)
                                  : null,
                            ),
                            const SizedBox(width: LayoutTokens.tight),
                          ],
                          Expanded(
                            child: Text(
                              'KitchenFlow',
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          PrototypeThemeToggle(
                            onPressed: () =>
                                ref.read(themeModeProvider.notifier).toggle(),
                          ),
                        ],
                      ),
                      const SizedBox(height: LayoutTokens.section),
                      if (wide)
                        Row(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(
                                  LayoutTokens.section,
                                ),
                                child: Column(
                                  children: [
                                    const SizedBox(
                                      width: 265,
                                      child: BrandPanel(),
                                    ),
                                    const SizedBox(height: LayoutTokens.large),
                                    Text(
                                      'Smart Orders. Smooth Kitchens.',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.titleLarge,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(child: Center(child: card)),
                          ],
                        )
                      else
                        Center(child: card),
                    ],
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
