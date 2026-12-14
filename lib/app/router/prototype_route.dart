import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

enum PrototypeRoute {
  welcome('/'),
  signIn('/login'),
  register('/register'),
  demo('/demo'),
  workspace('/workspace');

  const PrototypeRoute(this.path);

  final String path;

  void open(BuildContext context) => context.pushNamed<void>(name);

  void replaceStack(BuildContext context) => context.goNamed(name);

  void back(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      replaceStack(context);
    }
  }
}
