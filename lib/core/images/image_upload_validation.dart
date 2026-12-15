import 'dart:typed_data';

import 'food_image_data.dart';

const maxImagesPerMenuItem = 10;

/// Provisional decimal threshold until the server defines its 5 MB limit.
const provisionalMaxImageBytes = 5000000;

enum ImageUploadIssue {
  invalidImageCount,
  noAvailableSlot,
  missingReplacement,
  emptyFile,
  fileTooLarge,
  unsupportedExtension,
  mimeMismatch,
  signatureMismatch,
  corruptImage,
  decodeBudgetExceeded,
}

int remainingImageSlots(int currentImageCount) =>
    (maxImagesPerMenuItem - currentImageCount).clamp(0, maxImagesPerMenuItem);

/// Current count includes the cover. A replacement has zero additions.
ImageUploadIssue? validateImageSlots({
  required int currentImageCount,
  required int additions,
  bool replacingExisting = false,
}) {
  if (currentImageCount < 0 ||
      currentImageCount > maxImagesPerMenuItem ||
      additions < 0) {
    return ImageUploadIssue.invalidImageCount;
  }
  if (replacingExisting && currentImageCount == 0) {
    return ImageUploadIssue.missingReplacement;
  }
  return additions > remainingImageSlots(currentImageCount)
      ? ImageUploadIssue.noAvailableSlot
      : null;
}

/// Checks the selected bytes as supplied. It does not rewrite the file.
Future<ImageUploadIssue?> validateMenuImage({
  required String filename,
  required String mimeType,
  required Uint8List bytes,
  required int maxDecodedPixels,
}) async {
  if (bytes.isEmpty) return ImageUploadIssue.emptyFile;
  if (bytes.length > provisionalMaxImageBytes) {
    return ImageUploadIssue.fileTooLarge;
  }
  final format = FoodImageFormat.fromName(filename);
  if (format == null) return ImageUploadIssue.unsupportedExtension;
  if (format.mimeType != mimeType.trim().toLowerCase()) {
    return ImageUploadIssue.mimeMismatch;
  }
  if (FoodImageFormat.fromSignature(bytes) != format) {
    return ImageUploadIssue.signatureMismatch;
  }
  if (!format.hasEndMarker(bytes)) return ImageUploadIssue.corruptImage;

  try {
    await inspectFoodImage(
      bytes,
      maxDecodedPixels: maxDecodedPixels,
      inspect: (descriptor) async {
        final codec = await descriptor.instantiateCodec(
          targetWidth: 1,
          targetHeight: 1,
        );
        try {
          final frame = await codec.getNextFrame();
          frame.image.dispose();
        } finally {
          codec.dispose();
        }
      },
    );
  } on FoodImagePixelLimit {
    return ImageUploadIssue.decodeBudgetExceeded;
  } on Exception {
    return ImageUploadIssue.corruptImage;
  }
  return null;
}
