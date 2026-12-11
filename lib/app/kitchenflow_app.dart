import 'package:material_ui/material_ui.dart';

import '../design/prototype_components.dart';
import '../design/prototype_theme.dart';
import '../features/auth/auth_frame.dart';
import '../features/auth/credentials_screen.dart';
import '../features/auth/demo_screen.dart';
import '../features/welcome/welcome_screen.dart';
import '../features/workspace/workspace_screen.dart';
import 'prototype_session.dart';

class KitchenFlowApp extends StatefulWidget {
  const KitchenFlowApp({super.key});

  @override
  State<KitchenFlowApp> createState() => _KitchenFlowAppState();
}

class _KitchenFlowAppState extends State<KitchenFlowApp> {
  final _session = PrototypeSession();
  late final _lightTheme = buildPrototypeTheme(Brightness.light);
  late final _darkTheme = buildPrototypeTheme(Brightness.dark);

  @override
  void dispose() {
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _session,
      builder: (context, _) => MaterialApp(
        title: 'KitchenFlow',
        debugShowCheckedModeBanner: false,
        theme: _lightTheme,
        darkTheme: _darkTheme,
        themeMode: _session.themeMode,
        initialRoute: PrototypeRoute.welcome.path,
        routes: {
          PrototypeRoute.welcome.path: (_) => const WelcomeScreen(),
          PrototypeRoute.signIn.path: (_) =>
              CredentialsScreen(session: _session),
          PrototypeRoute.register.path: (_) =>
              CredentialsScreen(session: _session, registration: true),
          PrototypeRoute.demo.path: (_) => DemoScreen(session: _session),
          PrototypeRoute.workspace.path: (_) =>
              _WorkspaceGate(session: _session),
        },
      ),
    );
  }
}

class _WorkspaceGate extends StatelessWidget {
  const _WorkspaceGate({required this.session});

  final PrototypeSession session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final role = session.role;
        if (role != null) {
          return WorkspaceScreen(
            key: ValueKey(role),
            role: role,
            session: session,
          );
        }
        return AuthFrame(
          onToggleTheme: session.toggleTheme,
          child: PrototypeState.error(
            title: 'Demo session ended',
            detail: 'Sign in or choose a demo role to open a workspace.',
            action: FilledButton(
              onPressed: () => PrototypeRoute.signIn.replaceStack(context),
              child: const Text('Go to sign in'),
            ),
          ),
        );
      },
    );
  }
}
