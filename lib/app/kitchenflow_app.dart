import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/session/session_controller.dart';
import '../design/prototype_theme.dart';
import '../features/auth/auth_controller.dart';
import 'prototype_session.dart';
import 'router/app_router.dart';
import 'startup_transition.dart';
import 'theme_mode_provider.dart';

class KitchenFlowApp extends ConsumerStatefulWidget {
  const KitchenFlowApp({super.key, this.firstFramePresented});

  final Future<void>? firstFramePresented;

  @override
  ConsumerState<KitchenFlowApp> createState() => _KitchenFlowAppState();
}

class _KitchenFlowAppState extends ConsumerState<KitchenFlowApp> {
  static final _lightTheme = buildPrototypeTheme(Brightness.light);
  static final _darkTheme = buildPrototypeTheme(Brightness.dark);
  late bool _starting = ref.read(sessionStoreProvider) != null;

  @override
  void initState() {
    super.initState();
    if (_starting) {
      Future<void>.microtask(() async {
        if (!mounted) return;
        await ref.read(authControllerProvider.notifier).restore();
        if (mounted) setState(() => _starting = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(productionSessionProvider, (_, session) {
      if (session.isVerified) {
        ref.read(prototypeSessionProvider.notifier).signOut();
      }
    });
    final status = ref.watch(authControllerProvider);
    final verifying = _starting || status.isBusy(AuthAction.restore);
    return MaterialApp.router(
      title: 'KitchenFlow',
      debugShowCheckedModeBanner: false,
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: ref.watch(appRouterProvider),
      builder: kIsWeb
          ? null
          : (context, child) => StartupTransition(
              verifying: verifying,
              firstFramePresented: widget.firstFramePresented,
              message:
                  status.loadingMessage ?? AuthAction.restore.loadingMessage,
              child: child!,
            ),
    );
  }
}
