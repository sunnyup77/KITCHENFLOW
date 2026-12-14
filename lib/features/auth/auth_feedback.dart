import 'package:material_ui/material_ui.dart';

import '../../design/kitchenflow_pulse.dart';
import '../../design/prototype_theme.dart';
import 'auth_controller.dart';
import 'auth_frame.dart';

class AuthFeedback extends StatelessWidget {
  const AuthFeedback(this.message, {super.key, this.error = false});

  final String message;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: LayoutTokens.small),
        child: Text(
          message,
          style: TextStyle(
            color: error ? colors.error : colors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class SessionRecoveryScreen extends StatelessWidget {
  const SessionRecoveryScreen({
    super.key,
    required this.action,
    required this.status,
    required this.retry,
    required this.signOutOnDevice,
  });

  final AuthAction action;
  final AuthViewState status;
  final VoidCallback retry;
  final VoidCallback signOutOnDevice;

  @override
  Widget build(BuildContext context) {
    final loggingOut = action == AuthAction.logout;
    final pending = status.isBusy(action);
    return AuthFrame(
      showBack: false,
      child: pending
          ? KitchenFlowPulse(message: action.loadingMessage)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  loggingOut
                      ? 'Could not confirm sign-out'
                      : 'Could not verify your session',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: LayoutTokens.small),
                if (status.errorFor(action) case final message?)
                  AuthFeedback(message, error: true),
                const AuthFeedback(
                  'Signing out on this device clears the saved session. '
                  'Server revocation is unconfirmed.',
                ),
                FilledButton(onPressed: retry, child: const Text('Try again')),
                const SizedBox(height: LayoutTokens.tight),
                OutlinedButton(
                  onPressed: signOutOnDevice,
                  child: const Text('Sign out on this device'),
                ),
              ],
            ),
    );
  }
}
