import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';

final tableSelectionStorageProvider = Provider<FlutterSecureStorage>(
  (ref) => const FlutterSecureStorage(
    aOptions: AndroidOptions(
      storageNamespace: 'kitchenflow_checkout_preferences',
    ),
  ),
);

final tableSelectionCountProvider =
    AsyncNotifierProvider.autoDispose<TableSelectionCount, int>(
      TableSelectionCount.new,
    );

class TableSelectionCount extends AsyncNotifier<int> {
  String? _key() {
    final session = ref.read(productionSessionProvider);
    return session.isVerified &&
            session.role == StaffRole.orderTaker &&
            session.accountId != null
        ? 'quick-tables-${session.accountId}'
        : null;
  }

  @override
  Future<int> build() async {
    ref.watch(productionSessionProvider);
    final key = _key();
    if (key == null) return 10;
    final value = int.tryParse(
      await ref.watch(tableSelectionStorageProvider).read(key: key) ?? '',
    );
    return value != null && value >= 1 && value <= 100 ? value : 10;
  }

  Future<bool> save(int count) async {
    if (count < 1 || count > 100 || state.isLoading) return false;
    final key = _key();
    if (key == null) return false;
    final generation = ref.read(productionSessionProvider).generation;
    final storage = ref.read(tableSelectionStorageProvider);
    final previous = state;
    state = const AsyncLoading();
    var saved = false;
    try {
      await storage.write(key: key, value: '$count');
      saved = true;
      return true;
    } on PlatformException {
      return false;
    } finally {
      if (ref.mounted &&
          generation == ref.read(productionSessionProvider).generation) {
        state = saved ? AsyncData(count) : previous;
      }
    }
  }
}

class TableSelectionSettings extends ConsumerStatefulWidget {
  const TableSelectionSettings({super.key});
  @override
  ConsumerState<TableSelectionSettings> createState() =>
      _TableSelectionSettingsState();
}

class _TableSelectionSettingsState
    extends ConsumerState<TableSelectionSettings> {
  final _controller = TextEditingController();
  final _form = GlobalKey<FormState>();
  bool _edited = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = ref.watch(tableSelectionCountProvider);
    final value = count.asData?.value;
    if (!_edited && value != null && _controller.text != '$value') {
      _controller.text = '$value';
    }
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Choose how many numbered table shortcuts appear at checkout. Local to your account; no table occupancy or availability is tracked.',
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _controller,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(3),
            ],
            enabled: !count.isLoading,
            decoration: const InputDecoration(
              labelText: 'Quick-select table count',
              helperText: '1–100 tables · Default 10',
            ),
            onChanged: (_) => _edited = true,
            validator: (text) {
              final value = int.tryParse(text ?? '');
              return value == null || value < 1 || value > 100
                  ? 'Enter a number from 1 to 100.'
                  : null;
            },
          ),
          const SizedBox(height: 8),
          if (count.hasError)
            TextButton(
              onPressed: () => ref.invalidate(tableSelectionCountProvider),
              child: const Text('Reload table preference'),
            ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton(
              onPressed: count.isLoading
                  ? null
                  : () async {
                      if (!_form.currentState!.validate()) return;
                      final saved = await ref
                          .read(tableSelectionCountProvider.notifier)
                          .save(int.parse(_controller.text));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              saved
                                  ? 'Table shortcuts saved on this device.'
                                  : 'The table preference could not be saved.',
                            ),
                          ),
                        );
                      }
                    },
              child: Text(count.isLoading ? 'Saving…' : 'Save table count'),
            ),
          ),
        ],
      ),
    );
  }
}
