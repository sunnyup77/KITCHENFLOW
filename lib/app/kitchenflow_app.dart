import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../design/prototype_theme.dart';
import 'router/app_router.dart';
import 'theme_mode_provider.dart';

class KitchenFlowApp extends ConsumerWidget {
  const KitchenFlowApp({super.key});

  static final _lightTheme = buildPrototypeTheme(Brightness.light);
  static final _darkTheme = buildPrototypeTheme(Brightness.dark);

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp.router(
    title: 'KitchenFlow',
    debugShowCheckedModeBanner: false,
    theme: _lightTheme,
    darkTheme: _darkTheme,
    themeMode: ref.watch(themeModeProvider),
    routerConfig: ref.watch(appRouterProvider),
  );
}
