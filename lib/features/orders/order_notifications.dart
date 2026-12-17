import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';
import '../../core/session/network_link_provider.dart';
import '../../core/session/connectivity_state.dart';
import '../../design/prototype_theme.dart';
import 'order_repository.dart';
import 'order_sync.dart';

final orderSoundStorageProvider = Provider<FlutterSecureStorage>((ref) {
  return const FlutterSecureStorage(
    aOptions: AndroidOptions(storageNamespace: 'kitchenflow_order_preferences'),
  );
});

final orderSoundPreferenceProvider =
    AsyncNotifierProvider.autoDispose<OrderSoundPreference, bool>(
      OrderSoundPreference.new,
    );

class OrderSoundPreference extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final session = ref.watch(productionSessionProvider);
    final key = _soundKey(session);
    if (key == null) return false;
    final storage = ref.watch(orderSoundStorageProvider);
    return await storage.read(key: key) != 'off';
  }

  Future<bool> setEnabled(bool enabled) async {
    final session = ref.read(productionSessionProvider);
    final key = _soundKey(session);
    final previous = state.asData?.value;
    if (key == null || previous == null) return false;
    final storage = ref.read(orderSoundStorageProvider);
    state = const AsyncLoading();
    var saved = false;
    try {
      await storage.write(key: key, value: enabled ? 'on' : 'off');
      saved = true;
      return true;
    } on PlatformException {
      return false;
    } finally {
      if (ref.mounted &&
          ref.read(productionSessionProvider).generation ==
              session.generation) {
        state = AsyncData(saved ? enabled : previous);
      }
    }
  }
}

String? _soundKey(SessionState session) {
  if (!session.isVerified ||
      session.accountId == null ||
      session.role == null) {
    return null;
  }
  return 'order-sound-${session.accountId}-${session.role!.wireName}';
}

class OrderSoundSwitch extends ConsumerWidget {
  const OrderSoundSwitch({super.key, required this.role});

  final StaffRole role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preference = ref.watch(orderSoundPreferenceProvider);
    return SwitchListTile(
      title: Text(
        role == StaffRole.chef ? 'New order sound' : 'Order ready sound',
      ),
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
              if (!saved && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('The sound preference could not be saved.'),
                  ),
                );
              }
            },
    );
  }
}

enum OrderAlertTone { newOrder, ready }

OrderAlertTone? orderAlertTone(
  Iterable<OrderNotice> notices, {
  required bool enabled,
}) {
  if (!enabled) return null;
  for (final notice in notices) {
    switch (notice.kind) {
      case OrderNoticeKind.newOrder:
        return OrderAlertTone.newOrder;
      case OrderNoticeKind.ready:
        return OrderAlertTone.ready;
      default:
        break;
    }
  }
  return null;
}

const _audio = MethodChannel('kitchenflow/order_audio');

Future<void> _orderAudio(String method, [String? tone]) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await _audio.invokeMethod<void>(method, tone);
  } on PlatformException {
    // A platform audio failure does not affect visual notifications.
  } on MissingPluginException {
    // Non-Android test targets may have no audio channel.
  }
}

class OrderNotificationLayer extends ConsumerStatefulWidget {
  const OrderNotificationLayer({
    super.key,
    required this.child,
    required this.onOpen,
  });

  final Widget child;
  final void Function(RestaurantOrder) onOpen;

  @override
  ConsumerState<OrderNotificationLayer> createState() =>
      _OrderNotificationLayerState();
}

class _OrderNotificationLayerState
    extends ConsumerState<OrderNotificationLayer> {
  final _queue = Queue<OrderNotice>();
  final _seen = <(int, int, OrderNoticeKind)>{};
  Timer? _dismissal;

  void _showNext() {
    _dismissal?.cancel();
    if (_queue.isNotEmpty) {
      _dismissal = Timer(const Duration(seconds: 7), _dismiss);
    }
  }

  void _dismiss() {
    if (_queue.isEmpty) return;
    setState(_queue.removeFirst);
    _showNext();
  }

  void _clear() {
    _dismissal?.cancel();
    if (_queue.isNotEmpty) setState(_queue.clear);
    unawaited(_orderAudio('stop'));
  }

  @override
  void dispose() {
    _dismissal?.cancel();
    unawaited(_orderAudio('stop'));
    super.dispose();
  }

  void _enqueue(List<OrderNotice> notices, bool soundEnabled) {
    notices = notices
        .where(
          (notice) =>
              _seen.add((notice.order.id, notice.order.revision, notice.kind)),
        )
        .toList();
    if (notices.isEmpty) return;
    final start = _queue.isEmpty;
    setState(() => _queue.addAll(notices));
    if (start) _showNext();
    final tone = orderAlertTone(notices, enabled: soundEnabled);
    if (tone != null) unawaited(_orderAudio('play', tone.name));
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(productionSessionProvider);
    final sync = ref.watch(orderSyncProvider);
    ref.listen(productionSessionProvider.select((value) => value.generation), (
      _,
      _,
    ) {
      _seen.clear();
      _clear();
    });
    ref.listen(networkLinkProvider, (_, next) {
      if (next.asData?.value == NetworkLink.unavailable) _clear();
    });
    if (session.isVerified && sync != null) {
      ref.watch(orderSoundPreferenceProvider);
      ref.listen(orderForegroundProvider, (_, next) {
        if (next.asData?.value == false) _clear();
      });
      ref.listen(orderSyncStateProvider, (_, next) {
        final value = next.asData?.value;
        if (value == null || !identical(ref.read(orderSyncProvider), sync)) {
          return;
        }
        final preference = ref.read(orderSoundPreferenceProvider).asData?.value;
        if (ref.read(orderForegroundProvider).asData?.value == true) {
          _enqueue(value.notices, preference ?? false);
        }
      });
    }
    final notice = session.isVerified && sync != null && _queue.isNotEmpty
        ? _queue.first
        : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (notice != null)
          Align(
            alignment: Alignment.topCenter,
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(
                LayoutTokens.small,
                64,
                LayoutTokens.small,
                0,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Material(
                  elevation: 5,
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(LayoutTokens.cardRadius),
                  child: Padding(
                    padding: const EdgeInsets.all(LayoutTokens.small),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            _noticeText(notice),
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            TextButton(
                              onPressed: () {
                                final activeSync = ref.read(orderSyncProvider);
                                final order = activeSync
                                    ?.snapshot
                                    .ordersById[notice.order.id];
                                _dismiss();
                                if (identical(activeSync, sync) &&
                                    order != null) {
                                  widget.onOpen(order);
                                }
                              },
                              child: const Text('View order'),
                            ),
                            TextButton(
                              onPressed: _dismiss,
                              child: const Text('Dismiss'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

String _noticeText(OrderNotice notice) {
  final label = switch (notice.kind) {
    OrderNoticeKind.newOrder => 'New order',
    OrderNoticeKind.cancelled => 'Order cancelled',
    OrderNoticeKind.preparing => 'Preparation started',
    OrderNoticeKind.ready => 'Order ready',
    OrderNoticeKind.rejected => 'Order rejected',
  };
  final reason = notice.order.statusNote.trim();
  return [
    '$label · #${notice.order.id}',
    ?notice.order.serviceLabel,
    if (notice.kind == OrderNoticeKind.rejected && reason.isNotEmpty) reason,
  ].join('\n');
}
