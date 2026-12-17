import 'dart:typed_data';

sealed class FoodImageSource {
  const FoodImageSource();
}

final class NoFoodImage extends FoodImageSource {
  const NoFoodImage();
}

final class AssetFoodImage extends FoodImageSource {
  const AssetFoodImage(this.path);

  final String path;
}

final class MemoryFoodImage extends FoodImageSource {
  const MemoryFoodImage(this.bytes);

  final Uint8List bytes;
}

final class HttpsFoodImage extends FoodImageSource {
  HttpsFoodImage._(this.uri);

  factory HttpsFoodImage.parse(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null ||
        uri.scheme != 'https' ||
        !uri.hasAuthority ||
        uri.authority.contains('@') ||
        uri.port != 443 ||
        uri.hasFragment ||
        !RegExp(r'^[a-z0-9-]+(?:\.[a-z0-9-]+)*\.[a-z][a-z0-9-]*$')
            .hasMatch(uri.host) ||
        uri.host.endsWith('.local') ||
        uri.host.endsWith('.localhost') ||
        RegExp(r'[\s\\\x00-\x1f\x7f]').hasMatch(value)) {
      throw const FormatException('Invalid public image URL');
    }
    return HttpsFoodImage._(uri);
  }

  final Uri uri;
}

/// Presentation data keyed to the documented menu item ID.
final class MenuItemImages {
  const MenuItemImages({
    required this.menuItemId,
    this.cover = const NoFoodImage(),
    this.thumbnail = const NoFoodImage(),
  });

  final int menuItemId;
  final FoodImageSource cover;
  final FoodImageSource thumbnail;

  FoodImageSource get thumbnailOrCover =>
      thumbnail is NoFoodImage ? cover : thumbnail;
}

/// Future feature code requests a visible item's cover and thumbnail metadata.
abstract interface class MenuImageRepository {
  Future<MenuItemImages> loadForItem(int menuItemId);
}
