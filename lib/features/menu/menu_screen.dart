import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/session/session_controller.dart';
import '../../design/food_image.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';
import '../../design/skeleton_shimmer.dart';
import 'menu_controller.dart';
import 'menu_details_screen.dart';
import 'menu_editor.dart';
import 'menu_item.dart';
import 'menu_layout.dart';
import 'menu_repository.dart';

enum _Filter {
  all('All'),
  active('Active'),
  inactive('Inactive');

  const _Filter(this.label);
  final String label;
}

class MenuScreen extends ConsumerStatefulWidget {
  const MenuScreen({super.key});

  @override
  ConsumerState<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends ConsumerState<MenuScreen> {
  final _search = TextEditingController();
  var _filter = _Filter.all;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
    Future<void>.microtask(() {
      if (mounted) _refresh();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _search.dispose();
    super.dispose();
  }

  void _refresh() =>
      unawaited(ref.read(menuControllerProvider.notifier).refresh());

  void _openDetails(int itemId) {
    final generation = ref.read(productionSessionProvider).generation;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MenuItemDetailsScreen(
          itemId: itemId,
          sessionGeneration: generation,
        ),
      ),
    );
  }

  void _clearFilters() => setState(() {
    _filter = _Filter.all;
    _search.clear();
  });

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(menuControllerProvider);
    final repository = ref.watch(menuRepositoryProvider);
    final layout = ref.watch(menuLayoutProvider);
    final items = state.items;
    final activeCount = items?.where((item) => item.active).length;
    final query = _search.text.trim().toLowerCase();
    final matching = items
        ?.where(
          (item) =>
              (_filter == _Filter.all ||
                  item.active == (_filter == _Filter.active)) &&
              item.name.toLowerCase().contains(query),
        )
        .toList(growable: false);
    final canChange = state.canModify;
    final theme = Theme.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: LayoutBuilder(
          builder: (_, viewport) {
            final columns = viewport.maxWidth >= 880
                ? 4
                : viewport.maxWidth >= 620
                ? 3
                : viewport.maxWidth >= 345
                ? 2
                : 1;
            return CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    LayoutTokens.medium,
                    LayoutTokens.large,
                    LayoutTokens.medium,
                    LayoutTokens.medium,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Semantics(
                                    header: true,
                                    child: Text(
                                      'Menu',
                                      style: theme.textTheme.headlineMedium,
                                    ),
                                  ),
                                  Text(
                                    'Manage items, prices and availability.',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Refresh menu',
                              onPressed:
                                  repository.canRead &&
                                      !state.loading &&
                                      !state.saving
                                  ? () => _refresh()
                                  : null,
                              icon: const Icon(Icons.refresh),
                            ),
                          ],
                        ),
                        const SizedBox(height: LayoutTokens.medium),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FilledButton.icon(
                            onPressed: canChange && repository.canCreate
                                ? () => showMenuEditor(context)
                                : null,
                            icon: const Icon(Icons.add),
                            label: const Text('Add menu item'),
                          ),
                        ),
                        const SizedBox(height: LayoutTokens.medium),
                        _MenuCounts(total: items?.length, active: activeCount),
                        const SizedBox(height: LayoutTokens.medium),
                        TextField(
                          controller: _search,
                          enabled: items != null,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Search menu',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _search.text.isEmpty || items == null
                                ? null
                                : IconButton(
                                    tooltip: 'Clear search',
                                    onPressed: () => setState(_search.clear),
                                    icon: const Icon(Icons.clear),
                                  ),
                          ),
                        ),
                        const SizedBox(height: LayoutTokens.tight),
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          runSpacing: LayoutTokens.tight,
                          children: [
                            Wrap(
                              spacing: LayoutTokens.tight,
                              children: [
                                for (final filter in _Filter.values)
                                  ChoiceChip(
                                    label: Text(filter.label),
                                    selected: _filter == filter,
                                    onSelected: items == null
                                        ? null
                                        : (_) =>
                                              setState(() => _filter = filter),
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.padded,
                                  ),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final view in MenuLayout.values)
                                  IconButton(
                                    tooltip: view == MenuLayout.grid
                                        ? 'Grid view'
                                        : 'List view',
                                    isSelected: layout == view,
                                    onPressed: () => ref
                                        .read(menuLayoutProvider.notifier)
                                        .select(view),
                                    selectedIcon: Icon(
                                      view == MenuLayout.grid
                                          ? Icons.grid_view
                                          : Icons.view_list,
                                    ),
                                    icon: Icon(
                                      view == MenuLayout.grid
                                          ? Icons.grid_view_outlined
                                          : Icons.view_list_outlined,
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        if (state.loading && items != null)
                          const LinearProgressIndicator(
                            semanticsLabel: 'Refreshing menu',
                          ),
                        if (items != null && state.failure != null)
                          PrototypeCard(
                            child: PrototypeState.error(
                              title: 'Could not refresh menu',
                              detail:
                                  state.failure!.userMessage ??
                                  'Refresh when you are ready.',
                              action: TextButton(
                                onPressed: _refresh,
                                child: const Text('Try again'),
                              ),
                            ),
                          ),
                        if (state.needsReview) ...[
                          const SizedBox(height: LayoutTokens.small),
                          PrototypeCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Check the menu before saving again',
                                  style: theme.textTheme.titleLarge,
                                ),
                                const Text(
                                  'The change may have been applied. Refresh and check the current menu before retrying.',
                                ),
                                if (items != null && state.failure == null)
                                  TextButton(
                                    onPressed: state.loading
                                        ? null
                                        : ref
                                              .read(
                                                menuControllerProvider.notifier,
                                              )
                                              .acknowledgeReview,
                                    child: const Text('I checked the menu'),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (matching == null || matching.isEmpty)
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      LayoutTokens.medium,
                      0,
                      LayoutTokens.medium,
                      LayoutTokens.large,
                    ),
                    sliver: SliverToBoxAdapter(
                      child: _status(state, repository.canRead),
                    ),
                  )
                else
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(
                      LayoutTokens.medium,
                      0,
                      LayoutTokens.medium,
                      LayoutTokens.large,
                    ),
                    sliver: layout == MenuLayout.grid
                        ? SliverGrid.builder(
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: LayoutTokens.small,
                                  crossAxisSpacing: LayoutTokens.small,
                                  mainAxisExtent:
                                      viewport.maxWidth / columns * .58 +
                                      MediaQuery.textScalerOf(context)
                                          .scale(repository.canEdit ? 136 : 88),
                                ),
                            itemCount: matching.length,
                            itemBuilder: (_, index) => _itemCard(
                              matching[index],
                              true,
                              showEdit: repository.canEdit,
                              canChange: canChange,
                            ),
                          )
                        : SliverList.separated(
                            itemCount: matching.length,
                            itemBuilder: (_, index) => _itemCard(
                              matching[index],
                              false,
                              showEdit: repository.canEdit,
                              canChange: canChange,
                            ),
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: LayoutTokens.tight),
                          ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _itemCard(
    MenuItem item,
    bool grid, {
    required bool showEdit,
    required bool canChange,
  }) => _MenuCard(
    key: ValueKey(item.id),
    item: item,
    grid: grid,
    onOpen: () => _openDetails(item.id),
    showEdit: showEdit && item.id <= maximumMenuPathId,
    onEdit: canChange ? () => showMenuEditor(context, original: item) : null,
  );

  Widget _status(MenuState state, bool canRead) {
    final items = state.items;
    final failure = state.failure;
    if (items == null) {
      if (failure == null) return const _MenuSkeleton();
      final disabled = failure.kind == FailureKind.networkDisabled;
      final offline = failure.kind == FailureKind.networkUnavailable;
      return PrototypeCard(
        child: PrototypeState.error(
          title: disabled
              ? 'Menu access awaits approval'
              : offline
              ? 'You’re offline'
              : 'Menu unavailable',
          detail: disabled
              ? 'Live menu reads and changes are disabled in this build.'
              : failure.userMessage ?? 'Refresh when you are ready.',
          action: canRead
              ? FilledButton(
                  onPressed: () => _refresh(),
                  child: const Text('Try again'),
                )
              : null,
        ),
      );
    }
    final empty = items.isEmpty;
    return PrototypeCard(
      child: Column(
        children: [
          PrototypeState.empty(
            title: empty ? 'No menu items yet' : 'No matching items',
            detail: empty
                ? 'Items will appear here after they are added.'
                : 'Try another name or clear the filters.',
            icon: empty ? Icons.restaurant_menu : Icons.search_off,
          ),
          if (!empty)
            TextButton(
              onPressed: _clearFilters,
              child: const Text('Clear search and filters'),
            ),
        ],
      ),
    );
  }
}

class _MenuCounts extends StatelessWidget {
  const _MenuCounts({required this.total, required this.active});

  final int? total;
  final int? active;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final theme = Theme.of(context);
    final stats = [
      ('Total', total),
      ('Active', active),
      ('Inactive', total == null ? null : total! - active!),
    ];
    return Row(
      children: [
        for (final (index, (label, value)) in stats.indexed) ...[
          if (index > 0) const SizedBox(width: LayoutTokens.tight),
          Expanded(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: brand.card,
                border: Border.all(color: brand.border),
                borderRadius: BorderRadius.circular(LayoutTokens.fieldRadius),
              ),
              child: Padding(
                padding: const EdgeInsets.all(LayoutTokens.tight),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value == null
                          ? '—'
                          : MaterialLocalizations.of(context)
                                .formatDecimal(value),
                      semanticsLabel: value == null
                          ? '$label unavailable'
                          : null,
                      style: theme.textTheme.titleLarge,
                    ),
                    Text(label, style: theme.textTheme.labelMedium),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _MenuSkeleton extends StatelessWidget {
  const _MenuSkeleton();

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading menu',
    child: SkeletonShimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var index = 0; index < 3; index++) ...[
            const SizedBox(
              height: 88,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.all(
                    Radius.circular(LayoutTokens.fieldRadius),
                  ),
                ),
              ),
            ),
            const SizedBox(height: LayoutTokens.small),
          ],
        ],
      ),
    ),
  );
}

class _MenuCard extends StatelessWidget {
  const _MenuCard({
    super.key,
    required this.item,
    required this.grid,
    required this.onOpen,
    required this.showEdit,
    required this.onEdit,
  });

  final MenuItem item;
  final bool grid;
  final VoidCallback onOpen;
  final bool showEdit;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final brand = BrandColors.of(context);
    final theme = Theme.of(context);
    final information = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        Text(
          formatMenuPrice(item.pricePaise),
          style: theme.textTheme.titleSmall?.copyWith(color: brand.accent),
        ),
        Text(
          item.active ? 'Active' : 'Inactive',
          style: theme.textTheme.labelMedium?.copyWith(
            color: item.active ? brand.success : brand.mutedInk,
          ),
        ),
      ],
    );
    final edit = showEdit
        ? Tooltip(
            message: 'Edit ${item.name}',
            excludeFromSemantics: true,
            child: Semantics(
              label: 'Edit ${item.name}, item ${item.id}',
              excludeSemantics: true,
              enabled: onEdit != null,
              button: true,
              onTap: onEdit,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size(
                    LayoutTokens.touchTarget,
                    LayoutTokens.touchTarget,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: LayoutTokens.small,
                  ),
                  visualDensity: VisualDensity.standard,
                ),
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Edit', maxLines: 1),
              ),
            ),
          )
        : null;
    final preview = InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.all(LayoutTokens.tight),
        child: grid
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Expanded(child: FoodImage()),
                  const SizedBox(height: LayoutTokens.tight),
                  information,
                ],
              )
            : Row(
                children: [
                  const FoodImage(width: 72, height: 56),
                  const SizedBox(width: LayoutTokens.small),
                  Expanded(child: information),
                  if (edit == null) const Icon(Icons.chevron_right),
                ],
              ),
      ),
    );
    return Material(
      color: brand.card,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: brand.border),
        borderRadius: BorderRadius.circular(LayoutTokens.fieldRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: edit == null
          ? preview
          : grid
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: preview),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(
                      end: LayoutTokens.tight,
                    ),
                    child: edit,
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: preview),
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    end: LayoutTokens.tight,
                  ),
                  child: edit,
                ),
              ],
            ),
    );
  }
}
