import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/config/api_config.dart';
import '../../core/errors/app_failure.dart';
import '../../core/images/food_image_data.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_client_provider.dart';
import '../../core/network/foodsetu_endpoint.dart';
import '../../core/session/connectivity_state.dart';
import '../../core/session/network_link_provider.dart';
import '../../core/session/session_controller.dart';
import '../../core/session/session_state.dart';

typedef MenuPhoto = ({String name, String mimeType, Uint8List bytes});
typedef MenuImageTarget = ({MenuImage image, MenuImageVariant variant});

final menuImagesRepositoryProvider = Provider<MenuImagesRepository>((ref) {
  ref.watch(productionSessionProvider.select((session) => session.generation));
  final repository = MenuImagesRepository(
    ref.watch(apiClientProvider),
    ref.watch(apiConfigProvider),
    () => ref.read(networkLinkProvider.future),
  );
  ref.onDispose(repository.close);
  return repository;
});

final menuGalleryProvider = FutureProvider.autoDispose
    .family<List<MenuImage>, int>((ref, id) {
      final verified = ref.watch(
        productionSessionProvider.select((s) => s.isVerified),
      );
      final link = ref.watch(networkLinkProvider);
      if (!verified) throw const AppFailure(FailureKind.unauthorized);
      if (link.asData?.value == NetworkLink.unavailable) {
        throw const AppFailure(FailureKind.networkUnavailable);
      }
      final cancel = CancelToken();
      ref.onDispose(cancel.cancel);
      return ref
          .watch(menuImagesRepositoryProvider)
          .gallery(id, cancel: cancel);
    });

final protectedMenuImageProvider = FutureProvider.autoDispose
    .family<Uint8List, MenuImageTarget>((ref, target) {
      final verified = ref.watch(
        productionSessionProvider.select((s) => s.isVerified),
      );
      final link = ref.watch(networkLinkProvider);
      if (!verified) throw const AppFailure(FailureKind.unauthorized);
      if (link.asData?.value == NetworkLink.unavailable) {
        throw const AppFailure(FailureKind.networkUnavailable);
      }
      return ref.watch(menuImagesRepositoryProvider).download(target);
    });

final class MenuImage {
  const MenuImage({
    required this.id,
    required this.menuItemId,
    required this.revision,
    required this.position,
    required this.altText,
    required this.isCover,
    required this.mimeType,
    required this.full,
    required this.thumbnail,
  });

  final int id;
  final int menuItemId;
  final int revision;
  final int position;
  final String altText;
  final bool isCover;
  final String mimeType;
  final MenuImageFile full;
  final MenuImageFile thumbnail;

  Map<String, int> get reference => {'id': id, 'revision': revision};

  factory MenuImage.decode(Object? data) {
    if (data
        case {
          'id': final int id,
          'menu_item_id': final int menuId,
          'revision': final int revision,
          'position': final int position,
          'alt_text': final String altText,
          'is_cover': final bool isCover,
          'mime_type': final String mime,
          'created_at': String _,
          'updated_at': String _,
          'full': final Object full,
          'thumbnail': final Object thumbnail,
        }
        when id > 0 &&
            id <= 4294967295 &&
            menuId > 0 &&
            menuId <= 4294967295 &&
            revision > 0 &&
            position > 0 &&
            utf8.encode(altText).length <= 250 &&
            (mime == 'image/jpeg' || mime == 'image/png')) {
      return MenuImage(
        id: id,
        menuItemId: menuId,
        revision: revision,
        position: position,
        altText: altText,
        isCover: isCover,
        mimeType: mime,
        full: MenuImageFile.decode(full),
        thumbnail: MenuImageFile.decode(thumbnail),
      );
    }
    throw const FormatException('Invalid menu image');
  }
}

final class MenuImageFile {
  const MenuImageFile(this.url, this.bytes, this.width, this.height);

  final String url;
  final int bytes;
  final int width;
  final int height;

  factory MenuImageFile.decode(Object? data) {
    if (data
        case {
          'url': final String url,
          'bytes': final int bytes,
          'width': final int width,
          'height': final int height,
        }
        when url.isNotEmpty && bytes > 0 && width > 0 && height > 0) {
      return MenuImageFile(url, bytes, width, height);
    }
    throw const FormatException('Invalid menu image file');
  }
}

typedef _ImageKey = (
  int menuId,
  int id,
  int revision,
  MenuImageVariant variant,
);
typedef _CachedImage = ({Uint8List bytes, String etag});

final class MenuImagesRepository {
  MenuImagesRepository(this._api, this._config, this._link);

  final ApiClient _api;
  final ApiConfig _config;
  final Future<NetworkLink> Function() _link;
  static const _maxDecodedPixels = 12000000;
  static const _maxBufferedFile = 10 * 1024 * 1024;
  static const _cacheBudget = 12 * 1024 * 1024;
  final _cache = <_ImageKey, _CachedImage>{};
  final _downloads = <_ImageKey, Future<Uint8List>>{};
  final _fetchTokens = <CancelToken>{};
  final _mutations = <int>{};
  final _recoveryRequired = <int, Object>{};
  final _readWaiters = Queue<Completer<void>>();
  int _reading = 0;
  int _cacheSize = 0;
  bool _closed = false;

  bool get canRead => _api.hasTransportFor(FoodSetuOperation.listImages);
  bool get canWrite => _api.hasTransportFor(FoodSetuOperation.uploadImages);

  Future<void> _online() async {
    if (_closed) throw const AppFailure(FailureKind.cancelled);
    final link = await _link().timeout(
      _config.connectTimeout,
      onTimeout: () => throw const AppFailure(FailureKind.networkUnavailable),
    );
    if (link == NetworkLink.unavailable) {
      throw const AppFailure(FailureKind.networkUnavailable);
    }
    if (_closed) throw const AppFailure(FailureKind.cancelled);
  }

  Future<List<MenuImage>> gallery(int id, {CancelToken? cancel}) =>
      _galleryRequest(FoodSetuOperation.listImages, id, cancel: cancel);

  Future<List<MenuImage>> upload(
    int id,
    List<MenuPhoto> files,
    ProgressCallback progress, {
    CancelToken? cancel,
  }) {
    final form = FormData();
    for (final file in files) {
      form.files.add(MapEntry('images[]', _part(file)));
    }
    return _galleryRequest(
      FoodSetuOperation.uploadImages,
      id,
      body: form,
      progress: progress,
      cancel: cancel,
    );
  }

  Future<List<MenuImage>> replace(
    MenuImage image,
    MenuPhoto file,
    ProgressCallback progress, {
    CancelToken? cancel,
  }) {
    final form = FormData();
    form.fields.add(MapEntry('revision', image.revision.toString()));
    form.files.add(MapEntry('image', _part(file)));
    return _galleryRequest(
      FoodSetuOperation.replaceImage,
      image.menuItemId,
      imageId: image.id,
      body: form,
      progress: progress,
      cancel: cancel,
    );
  }

  Future<List<MenuImage>> editAlt(
    MenuImage image,
    String alt, {
    CancelToken? cancel,
  }) => _galleryRequest(
    FoodSetuOperation.editImage,
    image.menuItemId,
    imageId: image.id,
    body: {'revision': image.revision, 'alt_text': alt},
    cancel: cancel,
  );

  Future<List<MenuImage>> delete(MenuImage image, {CancelToken? cancel}) =>
      _galleryRequest(
        FoodSetuOperation.deleteImage,
        image.menuItemId,
        imageId: image.id,
        body: {'revision': image.revision},
        cancel: cancel,
      );

  Future<List<MenuImage>> cover(MenuImage image, {CancelToken? cancel}) =>
      _galleryRequest(
        FoodSetuOperation.selectImageCover,
        image.menuItemId,
        imageId: image.id,
        body: {'revision': image.revision},
        cancel: cancel,
      );

  Future<List<MenuImage>> reorder(
    int id,
    List<MenuImage> images, {
    CancelToken? cancel,
  }) => _galleryRequest(
    FoodSetuOperation.reorderImages,
    id,
    body: {
      'images': [for (final image in images) image.reference],
    },
    cancel: cancel,
  );

  MultipartFile _part(MenuPhoto file) => MultipartFile.fromBytes(
    file.bytes,
    filename: file.name,
    contentType: DioMediaType.parse(file.mimeType),
  );

  Future<List<MenuImage>> _galleryRequest(
    FoodSetuOperation operation,
    int id, {
    int? imageId,
    Object? body,
    ProgressCallback? progress,
    CancelToken? cancel,
  }) async {
    final mutation = operation != FoodSetuOperation.listImages;
    final recovery = _recoveryRequired[id];
    if (mutation && recovery != null) {
      throw const AppFailure(FailureKind.conflict);
    }
    if (mutation && !_mutations.add(id)) {
      throw const AppFailure(FailureKind.cancelled);
    }
    final cancellation = cancel ?? CancelToken();
    var dispatched = false;
    try {
      Future<List<MenuImage>> send() async {
        await _online();
        if (cancellation.isCancelled) {
          throw const AppFailure(FailureKind.cancelled);
        }
        dispatched = true;
        return _api.request(
          FoodSetuEndpoint(operation, id: id, imageId: imageId),
          body: body,
          onSendProgress: progress,
          cancelToken: cancellation,
          decode: (data) => _decodeGallery(data, id),
        );
      }

      final request = mutation ? send() : _read(send, cancellation);
      final images = await request.timeout(
        Duration(seconds: mutation ? 75 : 45),
        onTimeout: () {
          cancellation.cancel();
          throw const AppFailure(FailureKind.receiveTimeout);
        },
      );
      if (mutation) {
        for (final key in _cache.keys.where((key) => key.$1 == id).toList()) {
          _cacheSize -= _cache.remove(key)!.bytes.length;
        }
      } else if (recovery != null &&
          identical(_recoveryRequired[id], recovery)) {
        _recoveryRequired.remove(id);
      }
      return images;
    } on AppFailure catch (failure) {
      if (mutation && dispatched && _requiresRecovery(failure)) {
        _recoveryRequired[id] = Object();
      }
      rethrow;
    } finally {
      if (mutation) _mutations.remove(id);
    }
  }

  bool _requiresRecovery(AppFailure failure) => switch (failure.kind) {
    FailureKind.conflict ||
    FailureKind.staleRevision ||
    FailureKind.cancelled ||
    FailureKind.connectionTimeout ||
    FailureKind.sendTimeout ||
    FailureKind.receiveTimeout ||
    FailureKind.transport ||
    FailureKind.server ||
    FailureKind.invalidResponse ||
    FailureKind.unexpected => true,
    _ => false,
  };

  List<MenuImage> _decodeGallery(Object? data, int id) {
    if (data case {'images': final List<Object?> rows} when rows.length <= 10) {
      final images = rows.map(MenuImage.decode).toList()
        ..sort((a, b) => a.position.compareTo(b.position));
      if (images.every((image) => image.menuItemId == id) &&
          images.map((image) => image.id).toSet().length == images.length) {
        return List.unmodifiable(images);
      }
    }
    throw const FormatException('Invalid image gallery');
  }

  Future<Uint8List> download(MenuImageTarget target) {
    final image = target.image;
    final key = (image.menuItemId, image.id, image.revision, target.variant);
    return _downloads.putIfAbsent(key, () async {
      try {
        return await _read(() => _download(key, target));
      } finally {
        _downloads.remove(key);
      }
    });
  }

  Future<Uint8List> _download(_ImageKey key, MenuImageTarget target) async {
    await _online();
    final image = target.image;
    final file = target.variant == MenuImageVariant.thumbnail
        ? image.thumbnail
        : image.full;
    final endpoint = FoodSetuEndpoint(
      FoodSetuOperation.imageFile,
      id: image.menuItemId,
      imageId: image.id,
      variant: target.variant,
    );
    final expected = endpoint.resolve(_config);
    final resolved = _config.baseUri.resolve(file.url);
    _config.requireApprovedDestination(resolved);
    if (resolved != expected ||
        file.bytes > _maxBufferedFile ||
        file.width * file.height > _maxDecodedPixels) {
      throw const AppFailure(FailureKind.invalidResponse);
    }
    final cached = _cache.remove(key);
    _cacheSize -= cached?.bytes.length ?? 0;
    final token = CancelToken();
    _fetchTokens.add(token);
    try {
      final result = await _api.imageFile(
        endpoint,
        etag: cached?.etag,
        maxBytes: file.bytes,
        cancelToken: token,
      );
      final bytes = result.bytes ?? cached?.bytes;
      if (bytes == null ||
          bytes.length != file.bytes ||
          (result.bytes != null &&
              (result.mimeType != image.mimeType ||
                  FoodImageFormat.fromSignature(bytes)?.mimeType !=
                      image.mimeType))) {
        throw const AppFailure(FailureKind.invalidResponse);
      }
      await inspectFoodImage(
        bytes,
        maxDecodedPixels: _maxDecodedPixels,
        inspect: (descriptor) async {
          if (descriptor.width != file.width ||
              descriptor.height != file.height) {
            throw const AppFailure(FailureKind.invalidResponse);
          }
        },
      );
      if (_closed) throw const AppFailure(FailureKind.cancelled);
      final tag = result.etag;
      if (!result.noStore && tag != null) {
        while (_cache.isNotEmpty && _cacheSize + bytes.length > _cacheBudget) {
          _cacheSize -= _cache.remove(_cache.keys.first)!.bytes.length;
        }
        _cache[key] = (bytes: bytes, etag: tag);
        _cacheSize += bytes.length;
      }
      return bytes;
    } on FoodImagePixelLimit {
      throw const AppFailure(FailureKind.invalidResponse);
    } finally {
      _fetchTokens.remove(token);
    }
  }

  void close() {
    _closed = true;
    for (final token in _fetchTokens) {
      token.cancel();
    }
    _cache.clear();
    _cacheSize = 0;
    while (_readWaiters.isNotEmpty) {
      _readWaiters.removeFirst().complete();
    }
  }

  Future<T> _read<T>(
    Future<T> Function() operation, [
    CancelToken? cancel,
  ]) async {
    if (_reading < 3) {
      _reading++;
    } else {
      final ready = Completer<void>();
      _readWaiters.add(ready);
      await ready.future;
    }
    try {
      if (_closed || (cancel?.isCancelled ?? false)) {
        throw const AppFailure(FailureKind.cancelled);
      }
      return await operation();
    } finally {
      if (_readWaiters.isEmpty) {
        _reading--;
      } else {
        _readWaiters.removeFirst().complete();
      }
    }
  }
}

bool canManageMenuImages(WidgetRef ref) =>
    ref.watch(
      productionSessionProvider.select(
        (s) => s.isVerified && s.role == StaffRole.orderTaker,
      ),
    ) &&
    ref.watch(menuImagesRepositoryProvider).canWrite;
