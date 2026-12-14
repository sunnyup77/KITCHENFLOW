import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router/prototype_route.dart';
import '../../core/session/session_state.dart';
import '../../design/chef_hat_icon.dart';
import '../../design/kitchenflow_pulse.dart';
import '../../design/prototype_theme.dart';
import '../../design/sliding_segmented_control.dart';
import 'auth_api.dart';
import 'auth_controller.dart';
import 'auth_feedback.dart';
import 'auth_frame.dart';
import 'password_field.dart';
import 'registration_validation.dart';

enum _Field { name, mobile, password, confirmation, invitation }

class RegistrationScreen extends ConsumerStatefulWidget {
  const RegistrationScreen({super.key});

  @override
  ConsumerState<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends ConsumerState<RegistrationScreen> {
  final _controllers = {
    for (final field in _Field.values) field: TextEditingController(),
  };
  final _focusNodes = {for (final field in _Field.values) field: FocusNode()};
  final _edited = <_Field>{};
  final _blurredAfterEdit = <_Field>{};
  StaffRole? _role;
  VoidCallback? _cancelSubmission;

  @override
  void initState() {
    super.initState();
    for (final entry in _focusNodes.entries) {
      entry.value.addListener(() {
        if (!entry.value.hasFocus &&
            _edited.contains(entry.key) &&
            _error(entry.key) != null &&
            !_blurredAfterEdit.contains(entry.key)) {
          setState(() => _blurredAfterEdit.add(entry.key));
        }
      });
    }
  }

  @override
  void dispose() {
    final cancel = _cancelSubmission;
    if (cancel != null) scheduleMicrotask(cancel);
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  String _text(_Field field) => _controllers[field]!.text;

  String? _error(_Field field) => switch (field) {
    _Field.name => RegistrationValidation.name(_text(field)),
    _Field.mobile => RegistrationValidation.mobile(_text(field)),
    _Field.password => RegistrationValidation.password(_text(field)),
    _Field.confirmation => RegistrationValidation.confirmation(
      _text(field),
      _text(_Field.password),
    ),
    _Field.invitation => RegistrationValidation.invitation(_text(field)),
  };

  String? _visibleError(_Field field) =>
      _blurredAfterEdit.contains(field) ? _error(field) : null;

  bool get _canSubmit =>
      _role != null && _Field.values.every((field) => _error(field) == null);

  void _changed(_Field field) => setState(() {
    _edited.add(field);
    _blurredAfterEdit.removeWhere((field) => _error(field) == null);
  });

  Future<void> _submit() async {
    final role = _role;
    if (role == null || !_canSubmit || ref.read(authControllerProvider).busy) {
      return;
    }
    FocusScope.of(context).unfocus();
    final auth = ref.read(authControllerProvider.notifier);
    final submission = auth.register((
      name: _text(_Field.name),
      mobile: _text(_Field.mobile),
      password: _text(_Field.password),
      role: role,
      inviteCode: _text(_Field.invitation),
    ));
    _cancelSubmission = auth.formCancellation(AuthAction.register);
    await submission;
    if (!mounted) return;
    if (ModalRoute.of(context)?.isCurrent == true &&
        ref.read(authControllerProvider).notice == AuthNotice.registered) {
      PrototypeRoute.signIn.replaceStack(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final status = ref.watch(authControllerProvider);
    final available = ref.watch(authApiProvider).isRegistrationAvailable;
    final busy = status.isBusy(AuthAction.register);
    return AuthFrame(
      backEnabled: !busy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Create account',
              style: theme.textTheme.headlineMedium,
            ),
          ),
          const SizedBox(height: LayoutTokens.tight),
          if (status.errorFor(AuthAction.register) case final message?)
            AuthFeedback(message, error: true)
          else if (!available)
            const AuthFeedback('Service access is unavailable in this build.'),
          const SizedBox(height: LayoutTokens.small),
          ExcludeFocus(
            excluding: busy,
            child: AbsorbPointer(
              absorbing: busy,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _textField(_Field.name, 'Full name'),
                  const SizedBox(height: LayoutTokens.small),
                  _textField(
                    _Field.mobile,
                    'Mobile number',
                    hint: '10 digits',
                    keyboardType: TextInputType.phone,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(10),
                    ],
                  ),
                  const SizedBox(height: LayoutTokens.small),
                  _passwordField(_Field.password, 'Password'),
                  const SizedBox(height: LayoutTokens.small),
                  _passwordField(_Field.confirmation, 'Confirm password'),
                  const SizedBox(height: LayoutTokens.small),
                  Text('Role', style: theme.textTheme.labelLarge),
                  const SizedBox(height: LayoutTokens.tight),
                  SlidingSegmentedControl<StaffRole>(
                    first: SegmentOption(
                      value: StaffRole.orderTaker,
                      label: StaffRole.orderTaker.label,
                      icon: const Icon(Icons.assignment_outlined),
                    ),
                    second: SegmentOption(
                      value: StaffRole.chef,
                      label: StaffRole.chef.label,
                      icon: const ChefHatIcon(),
                    ),
                    value: _role,
                    onChanged: (role) => setState(() => _role = role),
                  ),
                  const SizedBox(height: LayoutTokens.small),
                  _textField(_Field.invitation, 'Invite code', submit: true),
                ],
              ),
            ),
          ),
          const SizedBox(height: LayoutTokens.large),
          FilledButton(
            onPressed: _canSubmit && !status.busy ? _submit : null,
            style: FilledButton.styleFrom(
              disabledForegroundColor: colors.onSurfaceVariant,
              disabledBackgroundColor: colors.onSurface.withValues(alpha: 0.12),
            ),
            child: busy
                ? KitchenFlowPulse(
                    message: AuthAction.register.loadingMessage,
                    compact: true,
                  )
                : const Text('Create account'),
          ),
          const SizedBox(height: LayoutTokens.small),
          TextButton(
            onPressed: busy ? null : () => PrototypeRoute.signIn.back(context),
            child: const Text('Back to sign in'),
          ),
        ],
      ),
    );
  }

  Widget _passwordField(_Field field, String label) => PasswordField(
    label: label,
    controller: _controllers[field]!,
    focusNode: _focusNodes[field],
    error: _visibleError(field),
    textInputAction: TextInputAction.next,
    onChanged: (_) => _changed(field),
  );

  Widget _textField(
    _Field field,
    String label, {
    String? hint,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    bool submit = false,
  }) {
    final error = _visibleError(field);
    return TextFormField(
      controller: _controllers[field],
      focusNode: _focusNodes[field],
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        error: error == null ? null : Text(error),
      ),
      keyboardType: keyboardType,
      textInputAction: submit ? TextInputAction.done : TextInputAction.next,
      inputFormatters: inputFormatters,
      onChanged: (_) => _changed(field),
      onFieldSubmitted: submit ? (_) => _submit() : null,
    );
  }
}
