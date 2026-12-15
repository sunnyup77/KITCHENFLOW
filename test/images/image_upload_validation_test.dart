import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/images/image_upload_validation.dart';

import 'image_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ImageUploadIssue?> check(
    Uint8List bytes, {
    String filename = 'fixture.png',
    String mime = 'image/png',
    int maxPixels = 20000,
  }) => validateMenuImage(
    filename: filename,
    mimeType: mime,
    bytes: bytes,
    maxDecodedPixels: maxPixels,
  );

  test('accepts genuine PNG and JPEG files without modifying bytes', () async {
    final original = Uint8List.fromList(bowlPng);
    expect(await check(bowlPng), isNull);
    expect(bowlPng, orderedEquals(original));
    expect(
      await check(bowlJpeg, filename: 'fixture.JPEG', mime: 'image/jpeg'),
      isNull,
    );
  });

  test(
    'checks filename, declared MIME type, and file signature separately',
    () async {
      expect(
        await check(bowlPng, filename: 'fixture.gif'),
        ImageUploadIssue.unsupportedExtension,
      );
      expect(
        await check(bowlPng, filename: 'fixture.jpg'),
        ImageUploadIssue.mimeMismatch,
      );
      expect(await check(bowlJpeg), ImageUploadIssue.signatureMismatch);
    },
  );

  test('rejects empty, truncated, and corrupt images', () async {
    expect(await check(Uint8List(0)), ImageUploadIssue.emptyFile);
    expect(
      await check(Uint8List.sublistView(bowlPng, 0, bowlPng.length - 1)),
      ImageUploadIssue.corruptImage,
    );
    final plausibleButCorrupt = Uint8List.fromList([
      ...bowlPng.take(8),
      ...bowlPng.skip(bowlPng.length - 12),
    ]);
    expect(await check(plausibleButCorrupt), ImageUploadIssue.corruptImage);
  });

  test('enforces encoded-byte and caller-supplied pixel boundaries', () async {
    expect(
      await check(Uint8List(provisionalMaxImageBytes)),
      ImageUploadIssue.signatureMismatch,
    );
    expect(
      await check(Uint8List(provisionalMaxImageBytes + 1)),
      ImageUploadIssue.fileTooLarge,
    );
    expect(await check(bowlPng, maxPixels: 120 * 90), isNull);
    expect(
      await check(bowlPng, maxPixels: 120 * 90 - 1),
      ImageUploadIssue.decodeBudgetExceeded,
    );
  });

  test('cover counts toward capacity and replacement preserves the count', () {
    const countIncludingCover = 10;
    expect(remainingImageSlots(countIncludingCover), 0);
    expect(remainingImageSlots(9), 1);
    expect(
      validateImageSlots(currentImageCount: countIncludingCover, additions: 1),
      ImageUploadIssue.noAvailableSlot,
    );
    expect(
      validateImageSlots(
        currentImageCount: countIncludingCover,
        additions: 0,
        replacingExisting: true,
      ),
      isNull,
    );
    expect(validateImageSlots(currentImageCount: 9, additions: 1), isNull);
    expect(
      validateImageSlots(
        currentImageCount: 0,
        additions: 0,
        replacingExisting: true,
      ),
      ImageUploadIssue.missingReplacement,
    );
    expect(
      validateImageSlots(currentImageCount: 11, additions: 0),
      ImageUploadIssue.invalidImageCount,
    );
  });
}
