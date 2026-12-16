import 'package:material_ui/material_ui.dart';

import '../../test/menu/menu_fixture.dart';

void main() {
  final server = MenuFixtureServer(
    mode: Uri.base.queryParameters['state'] ?? 'menu',
  );
  runApp(menuFixtureApp(server.transport));
}
