import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_mode_provider.dart';
import '../../core/session/session_state.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';

enum _Destination {
  home('Home', Icons.home_outlined, 'Your Order Taker workspace starts here.'),
  orders(
    'Orders',
    Icons.receipt_long_outlined,
    'Order tracking will appear here in a later milestone.',
  ),
  menu(
    'Menu',
    Icons.menu_book_outlined,
    'The restaurant menu will appear here in a later milestone.',
  ),
  kitchen(
    'Kitchen',
    Icons.soup_kitchen_outlined,
    'The kitchen queue will appear here in a later milestone.',
  ),
  history(
    'History',
    Icons.history,
    'Order history will appear here in a later milestone.',
  ),
  profile('Profile', Icons.person_outline, '');

  const _Destination(this.label, this.icon, this.detail);

  final String label;
  final IconData icon;
  final String detail;
}

class WorkspaceScreen extends ConsumerStatefulWidget {
  const WorkspaceScreen({
    super.key,
    required this.role,
    required this.onSignOut,
    this.isDemo = false,
  });

  final StaffRole role;
  final VoidCallback onSignOut;
  final bool isDemo;

  @override
  ConsumerState<WorkspaceScreen> createState() => _WorkspaceScreenState();
}

class _WorkspaceScreenState extends ConsumerState<WorkspaceScreen> {
  int _selectedIndex = 0;

  List<_Destination> get _destinations => switch (widget.role) {
    StaffRole.orderTaker => const [
      _Destination.home,
      _Destination.orders,
      _Destination.menu,
      _Destination.profile,
    ],
    StaffRole.chef => const [
      _Destination.kitchen,
      _Destination.history,
      _Destination.profile,
    ],
  };

  void _select(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    final destinations = _destinations;
    final destination = destinations[_selectedIndex];
    final wide = MediaQuery.sizeOf(context).width >= 720;

    return Scaffold(
      appBar: AppBar(
        title: const Text('KitchenFlow'),
        actions: [
          PrototypeThemeToggle(
            onPressed: () => ref.read(themeModeProvider.notifier).toggle(),
          ),
          IconButton(
            tooltip: 'Log out',
            onPressed: widget.onSignOut,
            icon: const Icon(Icons.logout),
          ),
          const SizedBox(width: LayoutTokens.tight),
        ],
      ),
      body: SafeArea(
        child: Row(
          children: [
            if (wide) ...[
              NavigationRail(
                selectedIndex: _selectedIndex,
                labelType: NavigationRailLabelType.all,
                onDestinationSelected: _select,
                destinations: [
                  for (final item in destinations)
                    NavigationRailDestination(
                      icon: Icon(item.icon),
                      label: Text(item.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
            ],
            Expanded(
              child: _WorkspaceContent(
                role: widget.role,
                isDemo: widget.isDemo,
                destination: destination,
                onSignOut: widget.onSignOut,
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: _select,
              destinations: [
                for (final item in destinations)
                  NavigationDestination(
                    icon: Icon(item.icon),
                    label: item.label,
                  ),
              ],
            ),
    );
  }
}

class _WorkspaceContent extends StatelessWidget {
  const _WorkspaceContent({
    required this.role,
    required this.isDemo,
    required this.destination,
    required this.onSignOut,
  });

  final StaffRole role;
  final bool isDemo;
  final _Destination destination;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      key: ValueKey(destination),
      padding: const EdgeInsets.all(LayoutTokens.large),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: PrototypeStatus(
                  label: isDemo ? '${role.label} demo' : role.label,
                  tone: StatusTone.success,
                ),
              ),
              const SizedBox(height: LayoutTokens.small),
              Semantics(
                header: true,
                child: Text(
                  destination.label,
                  style: theme.textTheme.headlineMedium,
                ),
              ),
              const SizedBox(height: LayoutTokens.large),
              PrototypeCard(
                child: destination == _Destination.profile
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isDemo ? 'Demo session' : 'Signed in',
                            style: theme.textTheme.titleLarge,
                          ),
                          const SizedBox(height: LayoutTokens.tight),
                          Text(
                            isDemo
                                ? 'Your role is kept in this tab until you log out or reload.'
                                : 'Your workspace access is assigned by FoodSetu.',
                          ),
                          const SizedBox(height: LayoutTokens.large),
                          OutlinedButton.icon(
                            onPressed: onSignOut,
                            icon: const Icon(Icons.logout),
                            label: const Text('Log out'),
                          ),
                        ],
                      )
                    : PrototypeState.empty(
                        title: '${destination.label} preview',
                        detail: destination.detail,
                        icon: destination.icon,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
