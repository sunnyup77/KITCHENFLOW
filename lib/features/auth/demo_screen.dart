import 'package:material_ui/material_ui.dart';

import '../../app/prototype_session.dart';
import '../../design/prototype_theme.dart';
import 'auth_frame.dart';

class DemoScreen extends StatelessWidget {
  const DemoScreen({super.key, required this.session});

  final PrototypeSession session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuthFrame(
      onToggleTheme: session.toggleTheme,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Choose a demo role',
              style: theme.textTheme.headlineMedium,
            ),
          ),
          const SizedBox(height: LayoutTokens.tight),
          Text(
            'Open a demo workspace without entering credentials.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: LayoutTokens.large),
          OutlinedButton.icon(
            onPressed: () => _enter(context, PrototypeRole.orderTaker),
            icon: const Icon(Icons.receipt_long_outlined),
            label: const Text('Enter as Order Taker'),
          ),
          const SizedBox(height: LayoutTokens.small),
          OutlinedButton.icon(
            onPressed: () => _enter(context, PrototypeRole.chef),
            icon: const Icon(Icons.restaurant_outlined),
            label: const Text('Enter as Chef'),
          ),
        ],
      ),
    );
  }

  void _enter(BuildContext context, PrototypeRole role) {
    session.enter(role);
    PrototypeRoute.workspace.replaceStack(context);
  }
}
