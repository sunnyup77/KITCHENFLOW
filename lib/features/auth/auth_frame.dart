import 'package:material_ui/material_ui.dart';

import '../../app/prototype_session.dart';
import '../../design/brand_panel.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';

class AuthFrame extends StatelessWidget {
  const AuthFrame({
    super.key,
    required this.child,
    required this.onToggleTheme,
  });

  final Widget child;
  final VoidCallback onToggleTheme;

  @override
  Widget build(BuildContext context) {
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
                          IconButton(
                            tooltip: 'Back',
                            icon: const Icon(Icons.arrow_back),
                            onPressed: () {
                              if (Navigator.of(context).canPop()) {
                                Navigator.of(context).pop();
                              } else {
                                PrototypeRoute.welcome.replaceStack(context);
                              }
                            },
                          ),
                          const SizedBox(width: LayoutTokens.tight),
                          Expanded(
                            child: Text(
                              'KitchenFlow',
                              style: theme.textTheme.titleLarge,
                            ),
                          ),
                          PrototypeThemeToggle(onPressed: onToggleTheme),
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
