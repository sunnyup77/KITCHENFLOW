import 'package:material_ui/material_ui.dart';

import '../../app/startup_mark.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';

class WorkspaceHeader extends StatelessWidget implements PreferredSizeWidget {
  const WorkspaceHeader({super.key, required this.onToggleTheme});

  final VoidCallback onToggleTheme;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final theme = Theme.of(context);
    return AppBar(
      backgroundColor: brand.card,
      surfaceTintColor: Colors.transparent,
      titleSpacing: LayoutTokens.medium,
      title: Row(
        children: [
          CustomPaint(
            size: const Size.square(30),
            painter: StartupMark(brand.ink),
          ),
          const SizedBox(width: LayoutTokens.tight),
          Flexible(
            child: Text.rich(
              TextSpan(
                text: 'Kitchen',
                children: [
                  TextSpan(
                    text: 'Flow',
                    style: TextStyle(color: brand.accent),
                  ),
                ],
              ),
              semanticsLabel: 'KitchenFlow',
              style: theme.textTheme.titleLarge?.copyWith(color: brand.ink),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      actions: [
        PrototypeThemeToggle(onPressed: onToggleTheme),
        const SizedBox(width: LayoutTokens.tight),
      ],
    );
  }
}
