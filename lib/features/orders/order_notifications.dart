import 'dart:async';
import 'dart:collection';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session/session_controller.dart';
import '../../core/session/network_link_provider.dart';
import '../../core/session/connectivity_state.dart';
import '../../design/prototype_theme.dart';
import 'order_repository.dart';
import 'order_sync.dart';
import 'order_sounds.dart';

export 'order_sounds.dart';
export 'order_sound_settings.dart';

OrderAlertTone? orderAlertTone(
  Iterable<OrderNotice> notices, {
  required bool enabled,
}) {
  if (!enabled) return null;
  for (final notice in notices) {
    final tone = switch (notice.kind) {
      OrderNoticeKind.newOrder => OrderAlertTone.newOrder,
      OrderNoticeKind.ready => OrderAlertTone.ready,
      OrderNoticeKind.cancelled => OrderAlertTone.cancelled,
      OrderNoticeKind.rejected => OrderAlertTone.rejected,
      OrderNoticeKind.preparing => null,
    };
    if (tone != null) return tone;
  }
  return null;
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
  OrderAudioController? _audio;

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
    unawaited(_audio?.stop());
  }

  @override
  void dispose() {
    _dismissal?.cancel();
    final audio = _audio;
    scheduleMicrotask(() => unawaited(audio?.stop()));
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
    _audio?.notify({
      for (final notice in notices)
        ?orderAlertTone([notice], enabled: soundEnabled),
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(orderAudioProvider);
    _audio = ref.read(orderAudioProvider.notifier);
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
      ref.listen(orderSoundPreferenceProvider, (_, next) {
        if (next.asData?.value == false) {
          unawaited(_audio?.stop(automaticOnly: true));
        }
      });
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
