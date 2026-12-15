import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/images/food_image_source.dart';
import 'package:kitchenflow/core/images/public_image_downloads.dart';

import '../core/fake_transport.dart';
import 'image_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const host = 'images.example.test';
  HttpsFoodImage image([String path = 'bowl.png']) =>
      HttpsFoodImage.parse('https://$host/$path');

  PublicImageDownloads downloads(
    FakeTransport adapter, {
    int maxBytes = 100000,
    int maxPixels = 20000,
    int concurrency = 3,
  }) {
    final client = PublicImageDownloads(
      approvedHosts: const {host},
      adapter: adapter,
      maxBytes: maxBytes,
      maxDecodedPixels: maxPixels,
      concurrency: concurrency,
    );
    addTearDown(client.close);
    return client;
  }

  ResponseBody png() => ResponseBody.fromBytes(bowlPng, 200);
  Matcher getUnavailable() => throwsA(isA<PublicImageUnavailable>());

  test('rejects non-HTTPS, local hosts, credentials, and unexpected ports', () {
    for (final value in [
      'http://$host/photo.png',
      'file:///private/image',
      'data:image/png;base64,abc',
      'https://localhost/photo.png',
      'https://shop.local/photo.png',
      'https://127.0.0.1/photo.png',
      'https://[::1]/photo.png',
      'https://user@$host/photo.png',
      'https://$host:8443/photo.png',
      'https://$host/photo.png#fragment',
    ]) {
      expect(
        () => HttpsFoodImage.parse(value),
        throwsFormatException,
        reason: value,
      );
    }
    expect(image('bowl.png?fixture=visible').uri.host, host);
  });

  test(
    'production transport is absent and exact host checks fail closed',
    () async {
      final container = ProviderContainer.test();
      expect(container.read(publicImageDownloadsProvider), isNull);
      final adapter = FakeTransport((_) => png());
      final client = downloads(adapter);
      await expectLater(
        client.load(HttpsFoodImage.parse('https://$host.other.test/bowl.png')),
        getUnavailable(),
      );
      expect(adapter.requests, isEmpty);
    },
  );

  test('uses a separate GET without bearer or cookie headers', () async {
    final adapter = FakeTransport((_) => png());
    expect(await downloads(adapter).load(image()), orderedEquals(bowlPng));
    final request = adapter.requests.single;
    expect(request.method, 'GET');
    expect(request.data, isNull);
    expect(
      request.headers.keys.map((key) => key.toLowerCase()),
      isNot(contains('authorization')),
    );
    expect(
      request.headers.keys.map((key) => key.toLowerCase()),
      isNot(contains('cookie')),
    );
  });

  test('refuses redirects without contacting the destination', () async {
    final adapter = FakeTransport(
      (_) => ResponseBody.fromString(
        '',
        302,
        headers: {
          'location': ['https://unapproved.example.test/file.png'],
        },
      ),
    );
    await expectLater(downloads(adapter).load(image()), getUnavailable());
    expect(adapter.requests, hasLength(1));
    expect(adapter.requests.single.followRedirects, isFalse);
    expect(adapter.requests.single.maxRedirects, 0);
  });

  test('bounds even chunked responses and refuses oversized decodes', () async {
    final streamAdapter = FakeTransport(
      (_) =>
          ResponseBody(Stream.fromIterable([Uint8List(6), Uint8List(5)]), 200),
    );
    await expectLater(
      downloads(streamAdapter, maxBytes: 10).load(image()),
      getUnavailable(),
    );
    final largePixelAdapter = FakeTransport((_) => png());
    await expectLater(
      downloads(largePixelAdapter, maxPixels: 120 * 90 - 1).load(image()),
      getUnavailable(),
    );
  });

  test(
    'deduplicates in-flight URLs and bounds distinct queued reads',
    () async {
      final started = Completer<void>();
      final first = Completer<ResponseBody>();
      final adapter = FakeTransport((request) {
        if (request.uri.path == '/bowl.png') {
          started.complete();
          return first.future;
        }
        return png();
      });
      final client = downloads(adapter, concurrency: 1);
      final original = client.load(image());
      final repeated = client.load(image());
      final queued = client.load(image('second.png'));
      expect(identical(original, repeated), isTrue);
      await started.future;
      expect(adapter.requests, hasLength(1));
      first.complete(png());
      await Future.wait([original, repeated, queued]);
      expect(adapter.requests.map((request) => request.uri.path), [
        '/bowl.png',
        '/second.png',
      ]);
    },
  );

  test('uses cover only when a thumbnail is absent', () {
    const cover = AssetFoodImage('assets/cover.png');
    const thumb = AssetFoodImage('assets/thumb.png');
    expect(
      const MenuItemImages(menuItemId: 7, cover: cover).thumbnailOrCover,
      cover,
    );
    expect(
      const MenuItemImages(
        menuItemId: 7,
        cover: cover,
        thumbnail: thumb,
      ).thumbnailOrCover,
      thumb,
    );
  });
}
