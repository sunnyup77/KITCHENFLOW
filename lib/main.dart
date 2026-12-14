import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/kitchenflow_app.dart';
import 'core/logging/app_diagnostics.dart';

void main() {
  installUnhandledErrorReporting();
  runApp(ProviderScope(retry: (_, _) => null, child: const KitchenFlowApp()));
}
