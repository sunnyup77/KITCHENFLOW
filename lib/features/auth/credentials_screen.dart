import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/prototype_session.dart';
import '../../app/router/prototype_route.dart';
import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';
import '../../design/kitchenflow_pulse.dart';
import '../../design/prototype_theme.dart';
import 'auth_api.dart';
import 'auth_controller.dart';
import 'auth_feedback.dart';
import 'auth_frame.dart';
import 'password_field.dart';
import 'registration_validation.dart';

class CredentialsScreen extends ConsumerStatefulWidget {
  const CredentialsScreen({super.key});

  @override
  ConsumerState<CredentialsScreen> createState() => _CredentialsScreenState();
}

class _CredentialsScreenState extends ConsumerState<CredentialsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _mobile = TextEditingController();
  final _password = TextEditingController();
  VoidCallback? _cancelSubmission;

  @override
  void dispose() {
    final cancel = _cancelSubmission;
    if (cancel != null) scheduleMicrotask(cancel);
    _mobile.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(authControllerProvider).busy ||
        !_formKey.currentState!.validate()) {
      return;
    }
    FocusScope.of(context).unfocus();
    ref.read(prototypeSessionProvider.notifier).signOut();
    final auth = ref.read(authControllerProvider.notifier);
    final submission = auth.signIn((
      mobile: _mobile.text,
      password: _password.text,
    ));
    _cancelSubmission = auth.formCancellation(AuthAction.login);
    await submission;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = ref.watch(authControllerProvider);
    final session = ref.watch(productionSessionProvider);
    final available = ref.watch(authApiProvider).isAvailable;
    final busy = status.isBusy(AuthAction.login);
    final notice = switch (status.notice) {
      AuthNotice.registered => 'Account created. Sign in to continue.',
      AuthNotice.signedOut => 'You’re signed out.',
      AuthNotice.localSignOut =>
        'Signed out on this device. Server revocation is unconfirmed.',
      null when session.status == SessionStatus.expired =>
        'Your session expired. Sign in again.',
      null => null,
    };

    return AuthFrame(
      showBack: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text('Sign in', style: theme.textTheme.headlineMedium),
          ),
          const SizedBox(height: LayoutTokens.tight),
          if (notice != null) AuthFeedback(notice),
          if (session.failure?.userMessage case final message?)
            AuthFeedback(message, error: true),
          if (status.errorFor(AuthAction.login) case final message?)
            if (message != session.failure?.userMessage)
              AuthFeedback(message, error: true),
          if (!available && status.errorFor(AuthAction.login) == null)
            const AuthFeedback('Service access is unavailable in this build.'),
          Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ExcludeFocus(
                  excluding: busy,
                  child: AbsorbPointer(
                    absorbing: busy,
                    child: Column(
                      children: [
                        TextFormField(
                          controller: _mobile,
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
                          validator: (value) =>
                              RegistrationValidation.mobile(value ?? ''),
                        ),
                        const SizedBox(height: LayoutTokens.small),
                        PasswordField(
                          label: 'Password',
                          controller: _password,
                          textInputAction: TextInputAction.done,
                          onSubmitted: _submit,
                          validator: (value) =>
                              RegistrationValidation.password(value ?? ''),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: LayoutTokens.large),
                FilledButton(
                  onPressed: status.busy ? null : _submit,
                  child: busy
                      ? KitchenFlowPulse(
                          message: AuthAction.login.loadingMessage,
                          compact: true,
                        )
                      : const Text('Sign in'),
                ),
              ],
            ),
          ),
          const SizedBox(height: LayoutTokens.small),
          OutlinedButton(
            onPressed: busy ? null : () => PrototypeRoute.demo.open(context),
            child: const Text('Explore demo'),
          ),
          TextButton(
            onPressed: busy
                ? null
                : () => PrototypeRoute.register.open(context),
            child: const Text('Create account'),
          ),
        ],
      ),
    );
  }
}
