import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/session/session_controller.dart';
import '../design/prototype_theme.dart';
import '../features/auth/auth_controller.dart';
import '../features/orders/order_notifications.dart';
import '../features/orders/orders_screen.dart';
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
    final status = ref.watch(authControllerProvider);
    final verifying = _starting || status.isBusy(AuthAction.restore);
    final router = ref.watch(appRouterProvider);
    return MaterialApp.router(
      title: 'KitchenFlow',
      debugShowCheckedModeBanner: false,
      theme: _lightTheme,
      darkTheme: _darkTheme,
      themeMode: ref.watch(themeModeProvider),
      routerConfig: router,
      builder: kIsWeb
          ? null
          : (context, child) => StartupTransition(
              verifying: verifying,
              firstFramePresented: widget.firstFramePresented,
              message:
                  status.loadingMessage ?? AuthAction.restore.loadingMessage,
              child: OrderNotificationLayer(
                child: child!,
                onOpen: (order) =>
                    router.routerDelegate.navigatorKey.currentState?.push(
                      MaterialPageRoute<void>(
                        builder: (_) => OrderDetailScreen(initial: order),
                      ),
                    ),
              ),
            ),
    );
  }
}
