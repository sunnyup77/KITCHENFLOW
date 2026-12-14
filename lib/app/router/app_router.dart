import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/prototype_components.dart';
import '../../features/auth/auth_frame.dart';
import '../../features/auth/credentials_screen.dart';
import '../../features/auth/demo_screen.dart';
import '../../features/welcome/welcome_screen.dart';
import '../../features/workspace/workspace_screen.dart';
import '../prototype_session.dart';
import 'prototype_route.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  // Keep preview URLs in sync with the pages pushed onto the auth stack.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  final router = GoRouter(
    routes: [
      _route(PrototypeRoute.welcome, (_) => const WelcomeScreen()),
      _route(PrototypeRoute.signIn, (_) => const CredentialsScreen()),
      _route(
        PrototypeRoute.register,
        (_) => const CredentialsScreen(registration: true),
      ),
      _route(PrototypeRoute.demo, (_) => const DemoScreen()),
      _route(PrototypeRoute.workspace, (_) => const _WorkspaceGate()),
    ],
    errorBuilder: (context, _) => AuthFrame(
      child: PrototypeState.error(
        title: 'Page unavailable',
        detail: 'Return to the welcome screen to continue.',
        action: FilledButton(
          onPressed: () => PrototypeRoute.welcome.replaceStack(context),
          child: const Text('Go to welcome'),
        ),
      ),
    ),
  );
  ref.onDispose(router.dispose);
  return router;
});

GoRoute _route(PrototypeRoute route, WidgetBuilder builder) => GoRoute(
  name: route.name,
  path: route.path,
  builder: (context, _) => builder(context),
);

class _WorkspaceGate extends ConsumerWidget {
  const _WorkspaceGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(prototypeSessionProvider);
    if (role != null) {
      return WorkspaceScreen(key: ValueKey(role), role: role);
    }
    return AuthFrame(
      child: PrototypeState.error(
        title: 'Demo session ended',
        detail: 'Sign in or choose a demo role to open a workspace.',
        action: FilledButton(
          onPressed: () => PrototypeRoute.signIn.replaceStack(context),
          child: const Text('Go to sign in'),
        ),
      ),
    );
  }
}
