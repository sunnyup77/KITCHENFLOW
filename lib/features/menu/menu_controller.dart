import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/errors/app_failure.dart';
import '../../core/session/connectivity_state.dart';
import '../../core/session/network_link_provider.dart';
import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';
import 'menu_item.dart';
import 'menu_repository.dart';

final menuControllerProvider = NotifierProvider<MenuController, MenuState>(
  MenuController.new,
);

final class MenuState {
  const MenuState({
    this.items,
    this.loading = false,
    this.saving = false,
    this.needsReview = false,
    this.failure,
  });

  final List<MenuItem>? items;
  final bool loading;
  final bool saving;
  final bool needsReview;
  final AppFailure? failure;

  bool get canModify =>
      items != null && !loading && !saving && !needsReview && failure == null;

  MenuItem? itemById(int id) =>
      items?.where((item) => item.id == id).firstOrNull;
}

enum MenuSaveOutcome { confirmed, rejected, uncertain }

typedef MenuSaveResult = ({MenuSaveOutcome outcome, AppFailure? failure});

class MenuController extends Notifier<MenuState> {
  CancelToken? _pending;
  late int _generation;

  @override
  MenuState build() {
    final session = ref.watch(
      productionSessionProvider.select(
        (session) => (session.generation, session.isVerified, session.role),
      ),
    );
    final repository = ref.watch(menuRepositoryProvider);
    ref.onDispose(_cancelPending);
    _generation = session.$1;
    if (!session.$2 || session.$3 != StaffRole.orderTaker) {
      return const MenuState(failure: AppFailure(FailureKind.unauthorized));
    }
    if (!repository.canRead) {
      return const MenuState(failure: AppFailure(FailureKind.networkDisabled));
    }
    ref.listen(networkLinkProvider, (_, next) {
      if (next.asData?.value == NetworkLink.unavailable) _hideOffline();
    });
    return const MenuState();
  }

  bool get _isOrderTaker {
    final session = ref.read(productionSessionProvider);
    return session.isVerified && session.role == StaffRole.orderTaker;
  }

  void _cancelPending() {
    final request = _pending;
    _pending = null;
    request?.cancel();
  }

  bool _owns(CancelToken request) =>
      ref.mounted &&
      identical(request, _pending) &&
      ref.read(productionSessionProvider).generation == _generation;

  void _hideOffline() {
    final review = state.needsReview || state.saving;
    _cancelPending();
    state = MenuState(
      needsReview: review,
      failure: const AppFailure(FailureKind.networkUnavailable),
    );
  }

  Future<void> refresh() async {
    final repository = ref.read(menuRepositoryProvider);
    if (!_isOrderTaker || !repository.canRead || _pending != null) return;
    if (ref.read(networkLinkProvider).asData?.value ==
        NetworkLink.unavailable) {
      _hideOffline();
      return;
    }
    final previous = state;
    final request = _pending = CancelToken();
    state = MenuState(
      items: previous.items,
      loading: true,
      needsReview: previous.needsReview,
    );
    try {
      final link = await ref.read(networkLinkProvider.future);
      if (!_owns(request)) return;
      if (link == NetworkLink.unavailable) {
        _hideOffline();
        return;
      }
      final items = await repository.list(request);
      if (_owns(request)) {
        state = MenuState(items: items, needsReview: previous.needsReview);
      }
    } on AppFailure catch (failure) {
      if (_owns(request)) {
        state = MenuState(
          items: _canRetainMenu(failure) ? previous.items : null,
          needsReview: previous.needsReview,
          failure: failure,
        );
      }
    } finally {
      if (_owns(request)) _pending = null;
    }
  }

  void acknowledgeReview() {
    final items = state.items;
    if (items != null &&
        state.needsReview &&
        !state.loading &&
        state.failure == null) {
      state = MenuState(items: items);
    }
  }

  Future<MenuSaveResult> save(MenuDraft draft, {MenuItem? original}) async {
    final previous = state.items;
    final repository = ref.read(menuRepositoryProvider);
    if (!_isOrderTaker ||
        (original == null ? !repository.canCreate : !repository.canEdit)) {
      return _rejected(const AppFailure(FailureKind.forbidden));
    }
    if (ref.read(networkLinkProvider).asData?.value ==
        NetworkLink.unavailable) {
      _hideOffline();
      return _rejected(const AppFailure(FailureKind.networkUnavailable));
    }
    if (_pending != null ||
        previous == null ||
        state.needsReview ||
        state.failure != null) {
      return _rejected(const AppFailure(FailureKind.cancelled));
    }
    if (original != null && !previous.any((item) => item.id == original.id)) {
      return _rejected(const AppFailure(FailureKind.notFound));
    }
    final request = _pending = CancelToken();
    state = MenuState(items: previous, saving: true);
    try {
      final saved = original == null
          ? await repository.create(draft, request)
          : await repository.update(original, draft, request);
      if (!_owns(request)) return _interrupted();
      _pending = null;
      final confirmed = [
        for (final item in previous)
          if (item.id != saved.id) item,
        saved,
      ]..sort((left, right) => left.id.compareTo(right.id));
      state = MenuState(items: List.unmodifiable(confirmed));
      unawaited(refresh());
      return (outcome: MenuSaveOutcome.confirmed, failure: null);
    } on AppFailure catch (failure) {
      if (!_owns(request)) return _interrupted();
      if (_mayHaveSaved(failure)) {
        state = MenuState(needsReview: true, failure: failure);
        return (outcome: MenuSaveOutcome.uncertain, failure: failure);
      }
      state = MenuState(items: previous);
      return _rejected(failure);
    } finally {
      if (_owns(request)) _pending = null;
    }
  }

  MenuSaveResult _interrupted() => ref.mounted && state.needsReview
      ? (outcome: MenuSaveOutcome.uncertain, failure: state.failure)
      : _rejected(const AppFailure(FailureKind.cancelled));
}

MenuSaveResult _rejected(AppFailure failure) =>
    (outcome: MenuSaveOutcome.rejected, failure: failure);

bool _canRetainMenu(AppFailure failure) => switch (failure.kind) {
  FailureKind.connectionTimeout ||
  FailureKind.receiveTimeout ||
  FailureKind.sendTimeout ||
  FailureKind.transport ||
  FailureKind.rateLimited ||
  FailureKind.server ||
  FailureKind.invalidResponse ||
  FailureKind.unexpected => true,
  _ => false,
};

bool _mayHaveSaved(AppFailure failure) => switch (failure.kind) {
  FailureKind.transport ||
  FailureKind.connectionTimeout ||
  FailureKind.receiveTimeout ||
  FailureKind.sendTimeout ||
  FailureKind.server ||
  FailureKind.unexpected => true,
  FailureKind.invalidResponse => (failure.statusCode ?? 0) < 400,
  _ => false,
};
