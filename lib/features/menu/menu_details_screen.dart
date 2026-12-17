import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/errors/app_failure.dart';
import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';
import '../../design/prototype_components.dart';
import '../../design/prototype_theme.dart';
import '../../design/skeleton_shimmer.dart';
import 'menu_controller.dart';
import 'manage_menu_images.dart';
import 'menu_editor.dart';
import 'menu_image_widgets.dart';
import 'menu_images.dart';
import 'menu_item.dart';
import 'menu_repository.dart';

class MenuItemDetailsScreen extends ConsumerWidget {
  const MenuItemDetailsScreen({
    super.key,
    required this.itemId,
    required this.sessionGeneration,
  });

  final int itemId;
  final int sessionGeneration;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authorized = ref.watch(
      productionSessionProvider.select(
        (session) =>
            session.isVerified &&
            session.role == StaffRole.orderTaker &&
            session.generation == sessionGeneration,
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Item details')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: ListView(
              padding: const EdgeInsets.all(LayoutTokens.medium),
              children: [
                if (authorized)
                  _details(context, ref)
                else
                  const PrototypeCard(
                    child: PrototypeState.error(
                      title: 'Item details unavailable',
                      detail: 'Sign in as an Order Taker to view menu items.',
                      action: null,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _details(BuildContext context, WidgetRef ref) {
    final menu = ref.watch(menuControllerProvider);
    final repository = ref.watch(menuRepositoryProvider);
    final item = menu.itemById(itemId);
    final failure = menu.failure;
    void retry() => ref.read(menuControllerProvider.notifier).refresh();

    if (item == null) {
      if (menu.loading) {
        return Semantics(
          label: 'Loading item details',
          child: const SkeletonShimmer(
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: ColoredBox(color: Colors.white),
            ),
          ),
        );
      }
      if (failure != null) {
        return PrototypeCard(
          child: PrototypeState.error(
            title: failure.kind == FailureKind.networkUnavailable
                ? 'You’re offline'
                : 'Item details unavailable',
            detail: menu.needsReview
                ? 'The change may have been applied. Refresh and review the menu before editing again.'
                : failure.userMessage ?? 'Refresh the menu to try again.',
            action: repository.canRead
                ? FilledButton(onPressed: retry, child: const Text('Try again'))
                : null,
          ),
        );
      }
      return const PrototypeCard(
        child: PrototypeState.empty(
          title: 'Menu item unavailable',
          detail: 'This item is missing from the current menu.',
          icon: Icons.restaurant_menu,
        ),
      );
    }

    final theme = Theme.of(context);
    final brand = BrandColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The cover uses the shared image surface until gallery data is available.
        MenuCover(item.id, aspectRatio: 16 / 10),
        const SizedBox(height: LayoutTokens.medium),
        PrototypeCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(item.name, style: theme.textTheme.headlineSmall),
              ),
              const SizedBox(height: LayoutTokens.tight),
              Text(
                formatMenuPrice(item.pricePaise),
                style: theme.textTheme.titleLarge?.copyWith(
                  color: brand.accent,
                ),
              ),
              const SizedBox(height: LayoutTokens.medium),
              Wrap(
                spacing: LayoutTokens.medium,
                runSpacing: LayoutTokens.tight,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    item.active ? 'Active' : 'Inactive',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: item.active ? brand.success : brand.mutedInk,
                    ),
                  ),
                  Text('Item ID ${item.id}', style: theme.textTheme.bodyMedium),
                ],
              ),
              const SizedBox(height: LayoutTokens.tight),
              Text(
                item.active
                    ? 'This item can be selected for new orders.'
                    : 'This item cannot be selected for new orders.',
              ),
              if (repository.canEdit && item.id <= maximumMenuPathId) ...[
                const SizedBox(height: LayoutTokens.medium),
                FilledButton.icon(
                  onPressed: menu.canModify
                      ? () => showMenuEditor(context, original: item)
                      : null,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
              ],
              if (ref.watch(menuImagesRepositoryProvider).canRead)
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          ManageMenuImages(menuId: item.id, name: item.name),
                    ),
                  ),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: Text(
                    canManageMenuImages(ref) ? 'Manage images' : 'View images',
                  ),
                ),
            ],
          ),
        ),
        if (menu.loading)
          const LinearProgressIndicator(semanticsLabel: 'Refreshing menu'),
        if (failure != null || menu.needsReview) ...[
          const SizedBox(height: LayoutTokens.medium),
          PrototypeCard(
            child: failure != null
                ? PrototypeState.error(
                    title: 'Could not refresh menu',
                    detail:
                        failure.userMessage ?? 'Refresh the menu to try again.',
                    action: TextButton(
                      onPressed: retry,
                      child: const Text('Try again'),
                    ),
                  )
                : const Text(
                    'Return to Menu to review the change before editing again.',
                  ),
          ),
        ],
      ],
    );
  }
}
