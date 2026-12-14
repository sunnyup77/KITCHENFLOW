import 'package:material_ui/material_ui.dart';

class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.label,
    required this.controller,
    required this.textInputAction,
    this.focusNode,
    this.error,
    this.onChanged,
    this.onSubmitted,
    this.validator,
  });

  final String label;
  final TextEditingController controller;
  final TextInputAction textInputAction;
  final FocusNode? focusNode;
  final String? error;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final FormFieldValidator<String>? validator;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: widget.controller,
    focusNode: widget.focusNode,
    obscureText: _obscure,
    autocorrect: false,
    enableSuggestions: false,
    textInputAction: widget.textInputAction,
    onChanged: widget.onChanged,
    onFieldSubmitted: widget.onSubmitted == null
        ? null
        : (_) => widget.onSubmitted!(),
    decoration: InputDecoration(
      labelText: widget.label,
      error: switch (widget.error) {
        final String error => Text(error),
        null => null,
      },
      suffixIcon: IconButton(
        tooltip: _obscure ? 'Show password' : 'Hide password',
        onPressed: () => setState(() => _obscure = !_obscure),
        icon: Icon(
          _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
      ),
    ),
    validator: widget.validator,
  );
}
