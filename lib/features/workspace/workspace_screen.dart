import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_mode_provider.dart';
import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';
import 'order_taker_home.dart';
import 'order_taker_profile.dart';
import '../menu/menu_screen.dart';
import '../menu/menu_repository.dart';
import '../orders/new_order_screen.dart';
import '../orders/order_notifications.dart';
import '../orders/order_repository.dart';
import '../orders/orders_screen.dart';
import 'workspace_header.dart';

enum _Destination {
  home('Home', Icons.home_outlined, ''),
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
    this.displayName,
    this.mobileNumber,
  });

  final StaffRole role;
  final String? displayName;
  final String? mobileNumber;
  final VoidCallback onSignOut;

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
    final orderTaker = widget.role == StaffRole.orderTaker;
    final brand = BrandColors.of(context);
    void toggleTheme() => ref.read(themeModeProvider.notifier).toggle();

    return Scaffold(
      appBar: orderTaker
          ? WorkspaceHeader(onToggleTheme: toggleTheme)
          : AppBar(
              title: const Text('KitchenFlow'),
              actions: [
                PrototypeThemeToggle(onPressed: toggleTheme),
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
                backgroundColor: orderTaker ? brand.card : null,
                indicatorColor: orderTaker ? brand.artworkPanel : null,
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
              child: switch (destination) {
                _Destination.home => OrderTakerHome(
                  displayName: widget.displayName,
                  role: widget.role,
                  localDate: ref.read(sessionClockProvider)().toLocal(),
                  onOrders: () => _select(1),
                  onMenu: () => _select(2),
                  onNewOrder: ref.watch(menuRepositoryProvider).canRead
                      ? () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => NewOrderScreen(
                              onOrderPlaced: () {
                                if (mounted) _select(1);
                              },
                            ),
                          ),
                        )
                      : null,
                ),
                _Destination.profile when orderTaker => OrderTakerProfile(
                  displayName: widget.displayName,
                  mobileNumber: widget.mobileNumber,
                  role: widget.role,
                  onSignOut: widget.onSignOut,
                ),
                _Destination.menu when orderTaker => const MenuScreen(),
                _Destination.orders || _Destination.kitchen
                    when ref.watch(orderRepositoryProvider)?.canRead ?? false =>
                  OrdersScreen(key: ValueKey(destination), role: widget.role),
                _Destination.history
                    when ref.watch(orderRepositoryProvider)?.canRead ?? false =>
                  OrdersScreen(
                    key: ValueKey(destination),
                    role: widget.role,
                    history: true,
                  ),
                _ => _WorkspaceContent(
                  role: widget.role,
                  destination: destination,
                  onSignOut: widget.onSignOut,
                ),
              },
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              backgroundColor: orderTaker ? brand.card : null,
              indicatorColor: orderTaker ? brand.artworkPanel : null,
              surfaceTintColor: orderTaker ? Colors.transparent : null,
              animationDuration:
                  orderTaker && MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : null,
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
    required this.destination,
    required this.onSignOut,
  });

  final StaffRole role;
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
                  label: role.label,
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
                          Text('Signed in', style: theme.textTheme.titleLarge),
                          const SizedBox(height: LayoutTokens.tight),
                          const Text(
                            'Your workspace access is assigned by FoodSetu.',
                          ),
                          const SizedBox(height: LayoutTokens.small),
                          OrderSoundSettings(role: role),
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
