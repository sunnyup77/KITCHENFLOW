import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';
import '../../design/prototype_components.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/auth/auth_feedback.dart';
import '../../features/auth/auth_frame.dart';
import '../../features/auth/credentials_screen.dart';
import '../../features/auth/demo_screen.dart';
import '../../features/auth/registration_screen.dart';
import '../../features/workspace/workspace_screen.dart';
import '../prototype_session.dart';
import 'prototype_route.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  // Keep preview URLs in sync with the pages pushed onto the auth stack.
  GoRouter.optionURLReflectsImperativeAPIs = true;
  final changes = ValueNotifier(0);
  ref.listen(productionSessionProvider, (_, _) => changes.value++);
  ref.listen(authControllerProvider, (_, _) => changes.value++);
  final router = GoRouter(
    refreshListenable: changes,
    redirect: (_, route) {
      final path = route.matchedLocation;
      final auth = ref.read(authControllerProvider);
      final session = ref.read(productionSessionProvider);
      if (auth.isBusy(AuthAction.restore)) return null;
      if (auth.errorFor(AuthAction.restore) != null) {
        return path == PrototypeRoute.sessionRecovery.path
            ? null
            : PrototypeRoute.sessionRecovery.path;
      }
      if (session.isVerified && session.role != null) {
        return path == PrototypeRoute.staff.path
            ? null
            : PrototypeRoute.staff.path;
      }
      if (path == '/' ||
          path == PrototypeRoute.staff.path ||
          path == PrototypeRoute.sessionRecovery.path) {
        return PrototypeRoute.signIn.path;
      }
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => const SizedBox.shrink()),
      _route(PrototypeRoute.signIn, (_) => const CredentialsScreen()),
      _route(PrototypeRoute.register, (_) => const RegistrationScreen()),
      _route(PrototypeRoute.demo, (_) => const DemoScreen()),
      _route(PrototypeRoute.workspace, (_) => const _WorkspaceGate()),
      _route(PrototypeRoute.staff, (_) => const _StaffWorkspaceGate()),
      _route(
        PrototypeRoute.sessionRecovery,
        (_) => const _SessionRecoveryGate(),
      ),
    ],
    errorBuilder: (context, _) => AuthFrame(
      child: PrototypeState.error(
        title: 'Page unavailable',
        detail: 'Return to sign in to continue.',
        action: FilledButton(
          onPressed: () => PrototypeRoute.signIn.replaceStack(context),
          child: const Text('Go to sign in'),
        ),
      ),
    ),
  );
  ref.onDispose(() {
    router.dispose();
    changes.dispose();
  });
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
      return WorkspaceScreen(
        key: ValueKey(role),
        role: switch (role) {
          PrototypeRole.orderTaker => StaffRole.orderTaker,
          PrototypeRole.chef => StaffRole.chef,
        },
        isDemo: true,
        onSignOut: () {
          ref.read(prototypeSessionProvider.notifier).signOut();
          PrototypeRoute.signIn.replaceStack(context);
        },
      );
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

class _StaffWorkspaceGate extends ConsumerWidget {
  const _StaffWorkspaceGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(productionSessionProvider);
    final role = session.role;
    if (!session.isVerified || role == null) return const SizedBox.shrink();

    final status = ref.watch(authControllerProvider);
    final auth = ref.read(authControllerProvider.notifier);
    if (status.action == AuthAction.logout) {
      return SessionRecoveryScreen(
        action: AuthAction.logout,
        status: status,
        retry: auth.signOut,
        signOutOnDevice: () => auth.signOutOnDevice(from: AuthAction.logout),
      );
    }
    return WorkspaceScreen(
      key: ValueKey(session.generation),
      role: role,
      onSignOut: auth.signOut,
    );
  }
}

class _SessionRecoveryGate extends ConsumerWidget {
  const _SessionRecoveryGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.read(authControllerProvider.notifier);
    final status = ref.watch(authControllerProvider);
    if (status.isBusy(AuthAction.restore)) return const SizedBox.shrink();
    return SessionRecoveryScreen(
      action: AuthAction.restore,
      status: status,
      retry: auth.restore,
      signOutOnDevice: () => auth.signOutOnDevice(from: AuthAction.restore),
    );
  }
}
