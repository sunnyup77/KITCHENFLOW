import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/images/food_image_source.dart';
import '../../core/network/foodsetu_endpoint.dart';
import '../../core/session/connectivity_state.dart';
import '../../core/session/network_link_provider.dart';
import '../../core/session/session_controller.dart';
import '../../design/food_image.dart';
import 'menu_images.dart';

class MenuCover extends ConsumerWidget {
  const MenuCover(
    this.menuItemId, {
    super.key,
    this.width,
    this.height,
    this.aspectRatio = 4 / 3,
  });

  final int menuItemId;
  final double? width;
  final double? height;
  final double aspectRatio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final verified = ref.watch(
      productionSessionProvider.select((s) => s.isVerified),
    );
    final canRead = ref.watch(menuImagesRepositoryProvider).canRead;
    if (!verified || !canRead) {
      return FoodImage(width: width, height: height, aspectRatio: aspectRatio);
    }
    final gallery = ref.watch(menuGalleryProvider(menuItemId));
    final cover = gallery.asData?.value
        .where((photo) => photo.isCover)
        .firstOrNull;
    return cover == null
        ? FoodImage(
            width: width,
            height: height,
            aspectRatio: aspectRatio,
            loading: gallery.isLoading,
          )
        : MenuPhotoView(
            cover,
            width: width,
            height: height,
            aspectRatio: aspectRatio,
          );
  }
}

class MenuPhotoView extends ConsumerWidget {
  const MenuPhotoView(
    this.image, {
    super.key,
    this.variant = MenuImageVariant.thumbnail,
    this.width,
    this.height,
    this.aspectRatio = 4 / 3,
    this.fit = BoxFit.cover,
    this.showRetry = false,
  });

  final MenuImage image;
  final MenuImageVariant variant;
  final double? width;
  final double? height;
  final double aspectRatio;
  final BoxFit fit;
  final bool showRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(
      productionSessionProvider.select((s) => s.isVerified),
    );
    final offline =
        ref.watch(networkLinkProvider).asData?.value == NetworkLink.unavailable;
    if (!session || offline) {
      return FoodImage(width: width, height: height, aspectRatio: aspectRatio);
    }
    final provider = protectedMenuImageProvider((
      image: image,
      variant: variant,
    ));
    final result = ref.watch(provider);
    final data = result.asData?.value;
    final photo = FoodImage(
      source: data == null ? const NoFoodImage() : MemoryFoodImage(data),
      width: width,
      height: height,
      aspectRatio: aspectRatio,
      fit: fit,
      semanticLabel: image.altText.isEmpty ? 'Menu image' : image.altText,
      loading: result.isLoading,
    );
    if (!showRetry || !result.hasError) return photo;
    return Stack(
      alignment: Alignment.center,
      children: [
        photo,
        FilledButton(
          onPressed: () => ref.invalidate(provider),
          child: const Text('Retry image'),
        ),
      ],
    );
  }
}
