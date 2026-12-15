import 'dart:async';
import 'dart:collection';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'food_image_data.dart';
import 'food_image_source.dart';

// Production has neither an approved image host list nor an image adapter.
final publicImageDownloadsProvider = Provider<PublicImageDownloads?>(
  (ref) => null,
);

final class PublicImageUnavailable implements Exception {
  const PublicImageUnavailable();
}

/// Owns a separate credential-free client. The supplied adapter must honor
/// redirect and TLS settings. Stage C supplies adapters only in isolated tests.
final class PublicImageDownloads {
  PublicImageDownloads({
    required Set<String> approvedHosts,
    required HttpClientAdapter adapter,
    required this.maxBytes,
    required this.maxDecodedPixels,
    int concurrency = 3,
  }) : assert(maxBytes > 0 && maxDecodedPixels > 0 && concurrency > 0),
       _approvedHosts = Set.unmodifiable(
         approvedHosts.map((host) => host.toLowerCase()),
       ),
       _concurrency = concurrency,
       _client = Dio(
         BaseOptions(
           followRedirects: false,
           maxRedirects: 0,
           responseType: ResponseType.stream,
           connectTimeout: const Duration(seconds: 10),
           receiveTimeout: const Duration(seconds: 10),
           receiveDataWhenStatusError: false,
           validateStatus: (status) => status == 200,
         ),
       )..httpClientAdapter = adapter;

  final Set<String> _approvedHosts;
  final int maxBytes;
  final int maxDecodedPixels;
  final int _concurrency;
  final Dio _client;
  final _inFlight = <Uri, Future<Uint8List>>{};
  final _waiting = Queue<Completer<void>>();
  var _active = 0;
  var _closed = false;

  bool allows(HttpsFoodImage source) =>
      !_closed && !kIsWeb && _approvedHosts.contains(source.uri.host);

  Future<Uint8List> load(HttpsFoodImage source) {
    if (!allows(source)) return Future.error(const PublicImageUnavailable());
    final uri = source.uri;
    return _inFlight.putIfAbsent(
      uri,
      () => _read(uri).whenComplete(() {
        _inFlight.remove(uri);
      }),
    );
  }

  Future<void> _acquire() async {
    if (_active < _concurrency) {
      _active++;
    } else {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
  }

  Future<Uint8List> _read(Uri uri) async {
    await _acquire();
    try {
      if (_closed) throw const PublicImageUnavailable();
      final response = await _client.getUri<ResponseBody>(uri);
      final body = response.data;
      if (body == null) throw const PublicImageUnavailable();
      final length = int.tryParse(
        response.headers.value(Headers.contentLengthHeader) ?? '',
      );
      if (length != null && length > maxBytes) {
        await body.stream.listen(null).cancel();
        throw const PublicImageUnavailable();
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in body.stream.timeout(
        const Duration(seconds: 10),
      )) {
        if (chunk.length > maxBytes - bytes.length) {
          throw const PublicImageUnavailable();
        }
        bytes.add(chunk);
      }
      final data = bytes.takeBytes();
      final format = FoodImageFormat.fromSignature(data);
      if (_closed || format == null || !format.hasEndMarker(data)) {
        throw const PublicImageUnavailable();
      }
      await inspectFoodImage(
        data,
        maxDecodedPixels: maxDecodedPixels,
        inspect: (_) async {},
      );
      if (_closed) throw const PublicImageUnavailable();
      return data;
    } on Exception {
      // The public error excludes the URI, query, transport, and response.
      throw const PublicImageUnavailable();
    } finally {
      if (_waiting.isEmpty) {
        _active--;
      } else {
        _waiting.removeFirst().complete();
      }
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    while (_waiting.isNotEmpty) {
      _waiting.removeFirst().completeError(const PublicImageUnavailable());
    }
    _client.close(force: true);
  }
}
