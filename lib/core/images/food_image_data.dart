import 'dart:typed_data';
import 'dart:ui' as ui;

enum FoodImageFormat {
  jpeg('image/jpeg'),
  png('image/png');

  const FoodImageFormat(this.mimeType);

  final String mimeType;

  static FoodImageFormat? fromName(String filename) {
    final dot = filename.lastIndexOf('.');
    if (dot < 0) return null;
    return switch (filename.substring(dot + 1).toLowerCase()) {
      'jpeg' || 'jpg' => jpeg,
      'png' => png,
      _ => null,
    };
  }

  static FoodImageFormat? fromSignature(Uint8List bytes) {
    if (_matches(bytes, 0, const [0xff, 0xd8, 0xff])) return jpeg;
    if (_matches(bytes, 0, const [137, 80, 78, 71, 13, 10, 26, 10])) return png;
    return null;
  }

  bool hasEndMarker(Uint8List bytes) => switch (this) {
    jpeg => _matches(bytes, bytes.length - 2, const [0xff, 0xd9]),
    png => _matches(bytes, bytes.length - 12, const [
      0,
      0,
      0,
      0,
      73,
      69,
      78,
      68,
      174,
      66,
      96,
      130,
    ]),
  };
}

bool _matches(Uint8List bytes, int offset, List<int> marker) {
  if (offset < 0 || offset + marker.length > bytes.length) return false;
  for (var index = 0; index < marker.length; index++) {
    if (bytes[offset + index] != marker[index]) return false;
  }
  return true;
}

/// The pixel budget is a local decode guard and must be supplied by the caller.
Future<T> inspectFoodImage<T>(
  Uint8List bytes, {
  required int maxDecodedPixels,
  required Future<T> Function(ui.ImageDescriptor) inspect,
}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  try {
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    try {
      if (descriptor.width * descriptor.height > maxDecodedPixels) {
        throw const FoodImagePixelLimit();
      }
      return await inspect(descriptor);
    } finally {
      descriptor.dispose();
    }
  } finally {
    buffer.dispose();
  }
}

final class FoodImagePixelLimit implements Exception {
  const FoodImagePixelLimit();
}
