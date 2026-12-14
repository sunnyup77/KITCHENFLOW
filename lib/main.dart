import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/kitchenflow_app.dart';
import 'core/logging/app_diagnostics.dart';

void main() {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final startup = captureStartupTimings ? (Stopwatch()..start()) : null;
  installUnhandledErrorReporting();
  if (startup != null) {
    binding.addPostFrameCallback(
      (_) => reportStartupTiming('first_framework_frame', startup),
    );
    binding.waitUntilFirstFrameRasterized.then(
      (_) => reportStartupTiming('first_rasterized_frame', startup),
    );
  }
  runApp(
    ProviderScope(
      retry: (_, _) => null,
      child: KitchenFlowApp(
        firstFramePresented: binding.waitUntilFirstFrameRasterized,
      ),
    ),
  );
}
