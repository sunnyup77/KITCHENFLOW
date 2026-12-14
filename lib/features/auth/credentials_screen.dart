import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prototype_session.dart';
import '../../app/router/prototype_route.dart';
import '../../design/chef_hat_icon.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';
import '../../design/sliding_segmented_control.dart';
import 'auth_frame.dart';

class CredentialsScreen extends ConsumerStatefulWidget {
  const CredentialsScreen({super.key, this.registration = false});

  final bool registration;

  @override
  ConsumerState<CredentialsScreen> createState() => _CredentialsScreenState();
}

class _CredentialsScreenState extends ConsumerState<CredentialsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();
  PrototypeRole? _selectedRole;
  bool _submitting = false;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    final role = _selectedRole ?? PrototypeRole.orderTaker;
    FocusScope.of(context).unfocus();
    _formKey.currentState!.reset();
    _password.clear();
    setState(() => _submitting = true);

    // Let the local simulation show the submission state before navigation.
    await Future<void>.delayed(const Duration(milliseconds: 240));
    if (!mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) {
      setState(() => _submitting = false);
      return;
    }
    ref.read(prototypeSessionProvider.notifier).enter(role);
    PrototypeRoute.workspace.replaceStack(context);
  }

  @override
  Widget build(BuildContext context) {
    final registration = widget.registration;
    final theme = Theme.of(context);
    final title = registration ? 'Create account' : 'Sign in';

    return AuthFrame(
      child: _submitting
          ? PrototypeState.loading(
              title: registration ? 'Creating demo session…' : 'Signing in…',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.headlineMedium),
                ),
                const SizedBox(height: LayoutTokens.tight),
                Text(
                  registration
                      ? 'Simulated registration. Use fictional details only.'
                      : 'Use fictional details to simulate signing in as Order Taker, or choose a demo role.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: LayoutTokens.large),
                Form(
                  key: _formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (registration) ...[
                        TextFormField(
                          decoration: const InputDecoration(
                            labelText: 'Full name',
                          ),
                          textInputAction: TextInputAction.next,
                          validator: (value) =>
                              _required(value, 'Enter a fictional name.'),
                        ),
                        const SizedBox(height: LayoutTokens.small),
                      ],
                      TextFormField(
                        decoration: const InputDecoration(
                          labelText: 'Mobile number',
                          hintText: '10 digits',
                        ),
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(10),
                        ],
                        validator: (value) => value?.length == 10
                            ? null
                            : 'Enter a 10-digit demo mobile number.',
                      ),
                      const SizedBox(height: LayoutTokens.small),
                      _PasswordField(
                        label: 'Password',
                        controller: _password,
                        last: !registration,
                        onSubmitted: registration ? null : _submit,
                        validator: (value) => (value?.length ?? 0) >= 8 ? null : 'Use at least 8 characters for the demo password.',
                      ),
                      if (registration) ...[
                        const SizedBox(height: LayoutTokens.small),
                        _PasswordField(
                          label: 'Confirm password',
                          validator: (value) =>
                              value == _password.text &&
                                  (value?.isNotEmpty ?? false)
                              ? null
                              : 'The passwords must match.',
                        ),
                        const SizedBox(height: LayoutTokens.small),
                        FormField<PrototypeRole>(
                          validator: (role) =>
                              role == null ? 'Choose a demo role.' : null,
                          onReset: () => _selectedRole = null,
                          builder: (field) => Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Demo role',
                                style: theme.textTheme.labelLarge,
                              ),
                              const SizedBox(height: LayoutTokens.tight),
                              SlidingSegmentedControl<PrototypeRole>(
                                first: SegmentOption(
                                  value: PrototypeRole.orderTaker,
                                  label: PrototypeRole.orderTaker.label,
                                  icon: const Icon(Icons.assignment_outlined),
                                ),
                                second: SegmentOption(
                                  value: PrototypeRole.chef,
                                  label: PrototypeRole.chef.label,
                                  icon: const ChefHatIcon(),
                                ),
                                value: field.value,
                                hasError: field.hasError,
                                onChanged: (role) {
                                  _selectedRole = role;
                                  field.didChange(role);
                                },
                              ),
                              if (field.errorText case final error?) ...[
                                const SizedBox(height: 4),
                                Semantics(
                                  liveRegion: true,
                                  child: Text(
                                    error,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.error,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: LayoutTokens.small),
                        TextFormField(
                          decoration: const InputDecoration(
                            labelText: 'Invite code',
                            hintText: 'Any fictional code',
                          ),
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _submit(),
                          validator: (value) => _required(
                            value,
                            'Enter a fictional invite code.',
                          ),
                        ),
                      ],
                      const SizedBox(height: LayoutTokens.large),
                      FilledButton(
                        onPressed: _submit,
                        child: Text(
                          registration ? 'Create demo account' : 'Sign in',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: LayoutTokens.small),
                if (registration)
                  TextButton(
                    onPressed: () => PrototypeRoute.signIn.back(context),
                    child: const Text('Back to sign in'),
                  )
                else ...[
                  OutlinedButton(
                    onPressed: () => PrototypeRoute.demo.open(context),
                    child: const Text('Explore demo'),
                  ),
                  TextButton(
                    onPressed: () => PrototypeRoute.register.open(context),
                    child: const Text('Create account'),
                  ),
                ],
              ],
            ),
    );
  }

  String? _required(String? value, String message) =>
      value == null || value.trim().isEmpty ? message : null;
}

class _PasswordField extends StatefulWidget {
  const _PasswordField({
    required this.label,
    required this.validator,
    this.controller,
    this.last = false,
    this.onSubmitted,
  });

  final String label;
  final FormFieldValidator<String> validator;
  final TextEditingController? controller;
  final bool last;
  final VoidCallback? onSubmitted;

  @override
  State<_PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<_PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      autocorrect: false,
      enableSuggestions: false,
      textInputAction: widget.last
          ? TextInputAction.done
          : TextInputAction.next,
      onFieldSubmitted: widget.onSubmitted == null
          ? null
          : (_) => widget.onSubmitted!(),
      decoration: InputDecoration(
        labelText: widget.label,
        suffixIcon: IconButton(
          tooltip: _obscure ? 'Show password' : 'Hide password',
          onPressed: () => setState(() => _obscure = !_obscure),
          icon: Icon(
            _obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
        ),
      ),
      validator: widget.validator,
    );
  }
}
