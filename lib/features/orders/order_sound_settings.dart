import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session/session_state.dart';
import '../../design/prototype_theme.dart';
import 'order_sounds.dart';

class OrderSoundSettings extends ConsumerStatefulWidget {
  const OrderSoundSettings({
    super.key,
    required this.role,
    this.showHeading = true,
  });
  final StaffRole role;
  final bool showHeading;

  @override
  ConsumerState<OrderSoundSettings> createState() => _OrderSoundSettingsState();
}

class _OrderSoundSettingsState extends ConsumerState<OrderSoundSettings> {
  OrderAudioController? _audio;

  @override
  void dispose() {
    final audio = _audio;
    if (audio != null) {
      // Wait for route disposal to finish before updating shared widget state.
      scheduleMicrotask(() => unawaited(audio.stop(previewOnly: true)));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preference = ref.watch(orderSoundPreferenceProvider);
    final playback = ref.watch(orderAudioProvider);
    _audio = ref.read(orderAudioProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.showHeading) ...[
          Text(
            'Notification Sounds',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
        ],
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Play notification sounds'),
          subtitle: Text(
            preference.hasError
                ? 'The saved preference is unavailable. Visual alerts still appear.'
                : 'Visual alerts stay on when sound is off.',
          ),
          value: preference.value ?? false,
          onChanged: preference.isLoading
              ? null
              : preference.hasError
              ? (_) => ref.invalidate(orderSoundPreferenceProvider)
              : (enabled) async {
                  final saved = await ref
                      .read(orderSoundPreferenceProvider.notifier)
                      .setEnabled(enabled);
                  if (saved && !enabled) {
                    await _audio?.stop(automaticOnly: true);
                  }
                  if (!saved && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'The sound preference could not be saved.',
                        ),
                      ),
                    );
                  }
                },
        ),
        const Divider(height: 24),
        for (final tone in OrderAlertTone.forRole(widget.role))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tone.label,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: playback.tone == tone
                      ? 'Stop ${tone.label}'
                      : 'Preview ${tone.label}',
                  onPressed: playback.tone != null && playback.tone != tone
                      ? null
                      : () async {
                          if (playback.tone == tone) {
                            await _audio?.stop();
                            return;
                          }
                          final outcome = await _audio!.play(
                            tone,
                            preview: true,
                          );
                          if (context.mounted &&
                              {
                                SoundPlaybackOutcome.muted,
                                SoundPlaybackOutcome.unavailable,
                              }.contains(outcome)) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  outcome == SoundPlaybackOutcome.muted
                                      ? 'Sound is muted by your device settings.'
                                      : 'The sound could not be played. Please try again.',
                                ),
                              ),
                            );
                          }
                        },
                  icon: Icon(
                    playback.tone == tone
                        ? Icons.stop_rounded
                        : Icons.play_arrow_rounded,
                  ),
                ),
              ],
            ),
          ),
        if (playback.tone case final tone?)
          Semantics(
            liveRegion: true,
            child: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Playing: ${tone.label}',
                style: TextStyle(
                  color: BrandColors.of(context).accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
        Text(
          'Previews work with notification sounds off and respect device volume, silent mode and Do Not Disturb.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}
