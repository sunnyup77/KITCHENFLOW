import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../design/prototype_theme.dart';
import 'order_cart.dart';
import 'table_selection_settings.dart';

class OrderServiceEditor extends ConsumerStatefulWidget {
  const OrderServiceEditor({
    super.key,
    required this.cart,
    required this.enabled,
    required this.onSavingChanged,
    required this.onSaveErrorChanged,
  });
  final OrderCart cart;
  final bool enabled;
  final ValueChanged<bool> onSavingChanged;
  final ValueChanged<bool> onSaveErrorChanged;
  @override
  ConsumerState<OrderServiceEditor> createState() => _OrderServiceEditorState();
}

class _OrderServiceEditorState extends ConsumerState<OrderServiceEditor> {
  late final _reference = TextEditingController(text: widget.cart.reference);
  late final _notes = TextEditingController(text: widget.cart.notes);
  final _referenceFocus = FocusNode();
  final _notesFocus = FocusNode();
  int _saving = 0;
  bool _customTable = false;
  bool _expandedTables = false;
  String? _failure;
  final _failedEdits = <String, Future<void> Function()>{};

  @override
  void didUpdateWidget(covariant OrderServiceEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_saving == 0) _syncFields();
  }

  void _syncFields() {
    if (_failedEdits.isNotEmpty) return;
    final cart = ref.read(orderCartProvider).asData?.value ?? widget.cart;
    if (!_referenceFocus.hasFocus && _reference.text != cart.reference) {
      _reference.text = cart.reference;
    }
    if (!_notesFocus.hasFocus && _notes.text != cart.notes) {
      _notes.text = cart.notes;
    }
  }

  Future<void> _edit({
    OrderService? service,
    String? reference,
    String? notes,
    String? instruction,
    bool restoreAutomatic = false,
  }) async {
    if (!widget.enabled || widget.cart.pendingId != null) return;
    final editKey = notes != null
        ? 'notes'
        : reference != null
        ? 'reference'
        : service != null
        ? 'service'
        : restoreAutomatic
        ? 'restore'
        : 'instruction-$instruction';
    if (_saving++ == 0) widget.onSavingChanged(true);
    try {
      await ref
          .read(orderCartProvider.notifier)
          .updateServiceDetails(
            service: service,
            reference: reference,
            notes: notes,
            toggleInstruction: instruction,
            restoreAutomatic: restoreAutomatic,
          );
      if (mounted) {
        setState(() {
          _failedEdits.remove(editKey);
          if (_failedEdits.isEmpty) _failure = null;
        });
        widget.onSaveErrorChanged(_failedEdits.isNotEmpty);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _failure = 'Service details could not be saved. Please try again before submitting.';
          _failedEdits[editKey] = () => _edit(
            service: service,
            reference: reference,
            notes: notes,
            instruction: instruction,
            restoreAutomatic: restoreAutomatic,
          );
        });
        widget.onSaveErrorChanged(true);
      }
    } finally {
      if (mounted && --_saving == 0) {
        _syncFields();
        widget.onSavingChanged(false);
      }
    }
  }

  @override
  void dispose() {
    _reference.dispose();
    _notes.dispose();
    _referenceFocus.dispose();
    _notesFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cart = widget.cart;
    if (cart.pendingId != null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Saved service details',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Text(cart.payload['notes'] as String? ?? cart.overallNotes),
              const SizedBox(height: 8),
              const Text('Locked while the original submission is unresolved.'),
            ],
          ),
        ),
      );
    }
    final count = ref.watch(tableSelectionCountProvider).asData?.value ?? 10;
    final selected = int.tryParse(cart.reference.trim());
    final isQuick =
        selected != null &&
        selected >= 1 &&
        selected <= count &&
        '$selected' == cart.reference.trim();
    final custom = _customTable || cart.reference.isNotEmpty && !isQuick;
    final numbers = <int>[
      for (var i = 1; i <= min(count, 10); i++) i,
      if (isQuick && selected > 10) selected,
    ];
    final brand = BrandColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Service details', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Row(
          children: [
            for (final type in OrderService.values) ...[
              if (type != OrderService.values.first) const SizedBox(width: 10),
              Expanded(
                child: Semantics(
                  selected: cart.service == type,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 64),
                      backgroundColor: cart.service == type
                          ? brand.artworkPanel
                          : brand.card,
                      foregroundColor: brand.ink,
                      side: BorderSide(
                        color: cart.service == type
                            ? brand.accent
                            : brand.border,
                        width: cart.service == type ? 2 : 1,
                      ),
                    ),
                    onPressed: !widget.enabled
                        ? null
                        : () {
                            FocusScope.of(context).unfocus();
                            _customTable = false;
                            unawaited(_edit(service: type));
                          },
                    child: Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      alignment: WrapAlignment.center,
                      children: [
                        Icon(
                          type == OrderService.table
                              ? Icons.table_restaurant_outlined
                              : Icons.takeout_dining_outlined,
                        ),
                        Text(type == OrderService.table ? 'Table' : 'Takeaway'),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (cart.service == OrderService.table) ...[
          if (cart.reference.isEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text(
                'Choose a table, or use Other for a custom reference.',
              ),
            ),
          if (_expandedTables && count > 10)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 230),
              child: SingleChildScrollView(
                key: const ValueKey('expanded-tables'),
                child: _tableButtons(
                  [for (var i = 1; i <= count; i++) i],
                  cart,
                  custom,
                  includeOther: false,
                ),
              ),
            )
          else
            _tableButtons(numbers, cart, custom),
          if (_expandedTables && count > 10)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _tableButtons(const [], cart, custom),
            ),
          if (count > 10)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () =>
                    setState(() => _expandedTables = !_expandedTables),
                icon: Icon(
                  _expandedTables ? Icons.expand_less : Icons.expand_more,
                ),
                label: Text(
                  _expandedTables
                      ? 'Show fewer tables'
                      : 'Show all $count tables',
                ),
              ),
            ),
          if (custom) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _reference,
              focusNode: _referenceFocus,
              enabled: widget.enabled,
              decoration: const InputDecoration(
                labelText: 'Custom table reference',
              ),
              onChanged: (value) => unawaited(_edit(reference: value)),
            ),
          ],
        ] else ...[
          TextField(
            controller: _reference,
            focusNode: _referenceFocus,
            enabled: widget.enabled,
            decoration: const InputDecoration(
              labelText: 'Takeaway reference',
              helperText: 'Local reference; you can replace it with a name.',
              helperMaxLines: 2,
            ),
            onChanged: (value) => unawaited(_edit(reference: value)),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: !widget.enabled
                  ? null
                  : () {
                      _referenceFocus.unfocus();
                      unawaited(_edit(restoreAutomatic: true));
                    },
              icon: const Icon(Icons.restore),
              label: const Text('Restore automatic reference'),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text(
          'Preparation instructions',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final instruction in orderQuickInstructions)
              FilterChip(
                label: Text(instruction),
                selected: cart.quickInstructions.contains(instruction),
                onSelected: !widget.enabled
                    ? null
                    : (_) => unawaited(_edit(instruction: instruction)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _notes,
          focusNode: _notesFocus,
          enabled: widget.enabled,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(
            labelText: 'Additional instructions',
            helperMaxLines: 3,
            helperText:
                '${utf8.encode(cart.overallNotes).length} / 500 UTF-8 bytes including service details',
          ),
          onChanged: (value) => unawaited(_edit(notes: value)),
        ),
        if (_failure case final error?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(error, style: TextStyle(color: brand.error)),
          ),
        if (_failedEdits.isNotEmpty)
          TextButton(
            onPressed: () async {
              for (final retry in _failedEdits.values.toList()) {
                await retry();
              }
            },
            child: const Text('Retry saving details'),
          ),
      ],
    );
  }

  Widget _tableButtons(
    List<int> numbers,
    OrderCart cart,
    bool custom, {
    bool includeOther = true,
  }) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final number in [...numbers, if (includeOther) 0])
        Semantics(
          selected: number == 0
              ? custom
              : !custom && cart.reference.trim() == '$number',
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              backgroundColor:
                  (number == 0
                      ? custom
                      : !custom && cart.reference.trim() == '$number')
                  ? BrandColors.of(context).artworkPanel
                  : null,
              side: BorderSide(
                color:
                    (number == 0
                        ? custom
                        : !custom && cart.reference.trim() == '$number')
                    ? BrandColors.of(context).accent
                    : BrandColors.of(context).border,
              ),
            ),
            onPressed: !widget.enabled
                ? null
                : () {
                    FocusScope.of(context).unfocus();
                    setState(() => _customTable = number == 0);
                    if (number == 0) {
                      if (!custom) unawaited(_edit(reference: ''));
                    } else {
                      unawaited(_edit(reference: '$number'));
                    }
                  },
            child: Text(number == 0 ? 'Other' : '$number'),
          ),
        ),
    ],
  );
}
