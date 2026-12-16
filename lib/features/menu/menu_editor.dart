import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';
import '../../design/food_image.dart';
import '../../design/kitchenflow_pulse.dart';
import '../../design/prototype_theme.dart';
import 'menu_controller.dart';
import 'menu_item.dart';

Future<void> showMenuEditor(BuildContext context, {MenuItem? original}) async {
  final saved = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _MenuEditor(original: original),
  );
  if (saved == true && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          original == null ? 'Menu item added.' : 'Menu item updated.',
        ),
      ),
    );
  }
}

class _MenuEditor extends ConsumerStatefulWidget {
  const _MenuEditor({this.original});

  final MenuItem? original;

  @override
  ConsumerState<_MenuEditor> createState() => _MenuEditorState();
}

class _MenuEditorState extends ConsumerState<_MenuEditor> {
  late final _name = TextEditingController(text: widget.original?.name);
  late final _price = TextEditingController(
    text: widget.original == null
        ? null
        : menuPriceInput(widget.original!.pricePaise),
  );
  late var _active = widget.original?.active ?? true;
  late final _generation = ref.read(productionSessionProvider).generation;
  var _saving = false;
  var _dialogOpen = false;
  String? _failure;

  MenuDraft? get _draft {
    final price = parseRupees(_price.text);
    if (price == null || menuNameError(_name.text) != null) return null;
    return MenuDraft(name: _name.text, pricePaise: price, active: _active);
  }

  bool get _dirty {
    final original = widget.original;
    if (original == null) {
      return _name.text.trim().isNotEmpty || _price.text.trim().isNotEmpty;
    }
    return _name.text.trim() != original.name.trim() ||
        parseRupees(_price.text) != original.pricePaise ||
        _active != original.active;
  }

  @override
  void dispose() {
    _price.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<bool> _confirm(String title, String body, String action) async {
    if (_dialogOpen) return false;
    _dialogOpen = true;
    try {
      return await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text(title),
              content: Text(body),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(action),
                ),
              ],
            ),
          ) ??
          false;
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _close({bool discard = false, bool saved = false}) async {
    if (_saving || _dialogOpen) return;
    if (!discard &&
        _dirty &&
        !await _confirm(
          'Discard changes?',
          'Your unsaved changes will be lost.',
          'Discard',
        )) {
      return;
    }
    if (mounted && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.pop(context, saved);
    }
  }

  Future<void> _save() async {
    final draft = _draft;
    final original = widget.original;
    if (_saving || _dialogOpen || draft == null || !_dirty) return;
    if (original != null &&
        original.active != draft.active &&
        !await _confirm(
          draft.active ? 'Activate this item?' : 'Deactivate this item?',
          draft.active
              ? 'This item will be available for new orders.'
              : 'Inactive items cannot be selected for new orders.',
          draft.active ? 'Activate' : 'Deactivate',
        )) {
      return;
    }
    if (!mounted || _saving || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (!_canAccess(ref.read(productionSessionProvider))) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _failure = null;
    });
    final result = await ref
        .read(menuControllerProvider.notifier)
        .save(draft, original: original);
    if (!mounted) return;
    setState(() {
      _saving = false;
      _failure = result.failure?.userMessage;
    });
    if (result.outcome != MenuSaveOutcome.rejected) {
      await _close(
        discard: true,
        saved: result.outcome == MenuSaveOutcome.confirmed,
      );
    }
  }

  bool _canAccess(SessionState session) =>
      session.isVerified &&
      session.role == StaffRole.orderTaker &&
      session.generation == _generation;

  @override
  Widget build(BuildContext context) {
    final menu = ref.watch(menuControllerProvider);
    final authorized = ref.watch(productionSessionProvider.select(_canAccess));
    if (!authorized || menu.items == null) {
      return PopScope(
        canPop: !_saving,
        child: AlertDialog(
          title: Text(_saving ? 'Saving menu item' : 'Menu unavailable'),
          content: _saving
              ? const KitchenFlowPulse(
                  message: 'Saving menu item…',
                  compact: true,
                )
              : const Text('Return to the menu to check its current state.'),
          actions: [
            if (!_saving)
              TextButton(
                onPressed: () => _close(discard: true),
                child: const Text('Close'),
              ),
          ],
        ),
      );
    }
    final original = widget.original;
    return PopScope(
      canPop: !_saving && !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: AlertDialog(
        constraints: const BoxConstraints(maxWidth: 500),
        scrollable: true,
        title: Text(original == null ? 'Add menu item' : 'Edit menu item'),
        content: SizedBox(
          width: 420,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (original != null) ...[
                const FoodImage(height: 104),
                const SizedBox(height: LayoutTokens.small),
              ],
              TextFormField(
                controller: _name,
                enabled: !_saving,
                onChanged: (_) => setState(() {}),
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (value) => menuNameError(value ?? ''),
                decoration: const InputDecoration(labelText: 'Item name'),
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: LayoutTokens.small),
              TextFormField(
                controller: _price,
                enabled: !_saving,
                onChanged: (_) => setState(() {}),
                autovalidateMode: AutovalidateMode.onUserInteraction,
                validator: (value) => parseRupees(value ?? '') == null
                    ? 'Enter ₹0 to ₹1,00,000 with up to two decimals.'
                    : null,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Price in rupees',
                  prefixText: '₹',
                ),
              ),
              if (original != null) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Available for new orders'),
                  subtitle: Text(_active ? 'Active' : 'Inactive'),
                  value: _active,
                  onChanged: _saving
                      ? null
                      : (value) => setState(() => _active = value),
                ),
                const Text('Image management is unavailable.'),
              ],
              if ((_failure ?? menu.failure?.userMessage)
                  case final message?) ...[
                const SizedBox(height: LayoutTokens.tight),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : _close,
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed:
                _saving ||
                    menu.loading ||
                    menu.needsReview ||
                    menu.failure != null ||
                    !_dirty ||
                    _draft == null
                ? null
                : _save,
            child: _saving
                ? const KitchenFlowPulse(
                    message: 'Saving menu item…',
                    compact: true,
                  )
                : Text(original == null ? 'Create' : 'Save'),
          ),
        ],
      ),
    );
  }
}
