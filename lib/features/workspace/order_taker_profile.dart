import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme_mode_provider.dart';
import '../../core/config/app_version_provider.dart';
import '../../core/session/session_state.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';
import '../../design/sliding_segmented_control.dart';
import '../orders/order_notifications.dart';
import '../orders/table_selection_settings.dart';

class OrderTakerProfile extends ConsumerStatefulWidget {
  const OrderTakerProfile({
    super.key,
    required this.displayName,
    required this.mobileNumber,
    required this.role,
    required this.onSignOut,
  });

  final String? displayName;
  final String? mobileNumber;
  final StaffRole role;
  final VoidCallback onSignOut;

  @override
  ConsumerState<OrderTakerProfile> createState() => _OrderTakerProfileState();
}

class _OrderTakerProfileState extends ConsumerState<OrderTakerProfile> {
  bool _numberVisible = false;
  bool _confirming = false;

  Future<void> _confirmSignOut() async {
    if (_confirming) return;
    _confirming = true;
    if (_numberVisible) setState(() => _numberVisible = false);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        animationStyle: MediaQuery.disableAnimationsOf(context)
            ? AnimationStyle.noAnimation
            : null,
        builder: (context) => AlertDialog(
          title: const Text('Log out of KitchenFlow?'),
          content: const Text('Sign in again to access your workspace.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (ModalRoute.of(context)?.isCurrent == true) {
                  Navigator.of(context).pop(true);
                }
              },
              child: const Text('Log out'),
            ),
          ],
        ),
      );
      if (mounted && confirmed == true) widget.onSignOut();
    } finally {
      _confirming = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.displayName;
    final hasName = name != null && name.trim().isNotEmpty;
    final number = widget.mobileNumber;
    final hasNumber = number != null && number.trim().isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        LayoutTokens.medium,
        LayoutTokens.large,
        LayoutTokens.medium,
        LayoutTokens.large,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: LayoutBuilder(
            builder: (context, constraints) {
              const gap = LayoutTokens.medium;
              final width = constraints.maxWidth >= 700
                  ? (constraints.maxWidth - gap) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _AccountSummary(
                          name: hasName ? name : null,
                          role: widget.role,
                        ),
                        const SizedBox(height: gap),
                        _ProfileSection(
                          title: 'Account information',
                          children: [
                            _AccountField(
                              label: 'Full name',
                              value: hasName ? name : 'Unavailable',
                            ),
                            const Divider(height: LayoutTokens.large),
                            _AccountField(
                              label: 'Mobile number',
                              value: hasNumber
                                  ? (_numberVisible ? number : _mask(number))
                                  : 'Unavailable',
                              trailing: hasNumber
                                  ? IconButton(
                                      tooltip: _numberVisible
                                          ? 'Hide mobile number'
                                          : 'Show mobile number',
                                      constraints:
                                          const BoxConstraints.tightFor(
                                            width: LayoutTokens.touchTarget,
                                            height: LayoutTokens.touchTarget,
                                          ),
                                      onPressed: () => setState(
                                        () => _numberVisible = !_numberVisible,
                                      ),
                                      icon: Icon(
                                        _numberVisible
                                            ? Icons.visibility_off_outlined
                                            : Icons.visibility_outlined,
                                      ),
                                    )
                                  : null,
                            ),
                            const Divider(height: LayoutTokens.large),
                            _AccountField(
                              label: 'Account role',
                              value: widget.role.label,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _AppearanceSection(),
                        const SizedBox(height: gap),
                        const _ProfileSection(
                          title: 'Table Selection',
                          children: [TableSelectionSettings()],
                        ),
                        const SizedBox(height: gap),
                        _ProfileSection(
                          title: 'Notification Sounds',
                          children: [
                            OrderSoundSettings(
                              role: widget.role,
                              showHeading: false,
                            ),
                          ],
                        ),
                        const SizedBox(height: gap),
                        const _AboutSection(),
                        const SizedBox(height: gap),
                        OutlinedButton.icon(
                          onPressed: _confirmSignOut,
                          icon: const Icon(Icons.logout),
                          label: const Text('Log out'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Theme.of(context)
                                .colorScheme
                                .error,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

String _mask(String number) {
  final characters = number.characters;
  final length = characters.length;
  final visible = length > 4 ? 4 : 0;
  return '•' * (length - visible) + characters.takeLast(visible).toString();
}

class _AccountSummary extends StatelessWidget {
  const _AccountSummary({required this.name, required this.role});

  final String? name;
  final StaffRole role;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final theme = Theme.of(context);
    final words = name?.trim().split(RegExp(r'[\s\u0085]+')) ?? [];
    final initials = words.isEmpty
        ? null
        : words.first.characters.first.toUpperCase() +
              (words.length > 1
                  ? words.last.characters.first.toUpperCase()
                  : '');

    return PrototypeCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: CircleAvatar(
              radius: 25,
              backgroundColor: brand.accent,
              foregroundColor: brand.onAccent,
              child: initials == null
                  ? const Icon(Icons.person_outline)
                  : Padding(
                      padding: const EdgeInsets.all(LayoutTokens.tight),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          initials,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
            ),
          ),
          const SizedBox(width: LayoutTokens.small),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    name ?? 'Your account',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Authenticated FoodSetu account',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: brand.mutedInk,
                  ),
                ),
                PrototypeStatus(label: role.label, tone: StatusTone.success),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountField extends StatelessWidget {
  const _AccountField({
    required this.label,
    required this.value,
    this.trailing,
  });

  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 4),
              Text(value, style: theme.textTheme.bodyLarge),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _AppearanceSection extends ConsumerWidget {
  const _AppearanceSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return _ProfileSection(
      title: 'Appearance',
      children: [
        SlidingSegmentedControl<ThemeMode>(
          first: const SegmentOption(
            value: ThemeMode.light,
            label: 'Light',
            icon: Icon(Icons.light_mode_outlined),
          ),
          second: const SegmentOption(
            value: ThemeMode.dark,
            label: 'Dark',
            icon: Icon(Icons.dark_mode_outlined),
          ),
          value: dark ? ThemeMode.dark : ThemeMode.light,
          onChanged: ref.read(themeModeProvider.notifier).setMode,
        ),
      ],
    );
  }
}

class _AboutSection extends ConsumerWidget {
  const _AboutSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final version = ref.watch(appVersionProvider);
    final versionName = version.asData?.value;
    return _ProfileSection(
      title: 'About KitchenFlow',
      children: [
        Text('KitchenFlow', style: theme.textTheme.titleSmall),
        if (versionName != null)
          Text('Version $versionName')
        else if (!version.isLoading)
          const Text('Version unavailable'),
        const SizedBox(height: LayoutTokens.tight),
        Text(
          'Smart Orders. Smooth Kitchens.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _ProfileSection extends StatelessWidget {
  const _ProfileSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => PrototypeCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        const SizedBox(height: LayoutTokens.small),
        ...children,
      ],
    ),
  );
}
