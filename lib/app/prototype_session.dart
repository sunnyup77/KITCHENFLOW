import 'package:material_ui/material_ui.dart';

enum PrototypeRole {
  orderTaker('Order Taker'),
  chef('Chef');

  const PrototypeRole(this.label);

  final String label;
}

class PrototypeSession extends ChangeNotifier {
  PrototypeRole? _role;
  ThemeMode _themeMode = ThemeMode.light;

  PrototypeRole? get role => _role;
  ThemeMode get themeMode => _themeMode;

  void enter(PrototypeRole role) {
    _role = role;
    notifyListeners();
  }

  void signOut() {
    _role = null;
    notifyListeners();
  }

  void toggleTheme() {
    _themeMode = _themeMode == ThemeMode.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    notifyListeners();
  }
}

enum PrototypeRoute {
  welcome('/'),
  signIn('/login'),
  register('/register'),
  demo('/demo'),
  workspace('/workspace');

  const PrototypeRoute(this.path);

  final String path;

  void open(BuildContext context) =>
      Navigator.of(context).pushNamed<void>(path);

  void replaceStack(BuildContext context) {
    Navigator.of(context).pushNamedAndRemoveUntil<void>(path, (_) => false);
  }
}
