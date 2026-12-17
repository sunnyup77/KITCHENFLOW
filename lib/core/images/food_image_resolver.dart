import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import 'food_image_source.dart';
import 'public_image_downloads.dart';

ImageProvider<Object>? resolveFoodImage(
  FoodImageSource source, {
  required AssetBundle bundle,
  required PublicImageDownloads? downloads,
}) => switch (source) {
  AssetFoodImage(:final path)
      when path.startsWith('assets/') && !path.split('/').contains('..') =>
    ExactAssetImage(path, bundle: bundle),
  MemoryFoodImage(:final bytes) => MemoryImage(bytes),
  HttpsFoodImage() when downloads != null && downloads.allows(source) =>
    _PublicImage(source, downloads),
  _ => null,
};

final class _PublicImage extends ImageProvider<_PublicImage> {
  const _PublicImage(this.source, this.downloads);

  final HttpsFoodImage source;
  final PublicImageDownloads downloads;

  @override
  Future<_PublicImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(
    _PublicImage key,
    ImageDecoderCallback decode,
  ) => MultiFrameImageStreamCompleter(codec: _decode(decode), scale: 1);

  Future<ui.Codec> _decode(ImageDecoderCallback decode) async {
    final bytes = await downloads.load(source);
    return decode(await ui.ImmutableBuffer.fromUint8List(bytes));
  }

  @override
  bool operator ==(Object other) =>
      other is _PublicImage &&
      other.source.uri == source.uri &&
      identical(other.downloads, downloads);

  @override
  int get hashCode => Object.hash(source.uri, downloads);
}
