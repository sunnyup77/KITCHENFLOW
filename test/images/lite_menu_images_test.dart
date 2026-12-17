import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kitchenflow/core/config/api_config.dart';
import 'package:kitchenflow/core/errors/app_failure.dart';
import 'package:kitchenflow/core/network/api_client.dart';
import 'package:kitchenflow/core/network/foodsetu_endpoint.dart';
import 'package:kitchenflow/core/session/connectivity_state.dart';
import 'package:kitchenflow/features/menu/menu_images.dart';

import '../core/fake_transport.dart';
import 'image_fixtures.dart';

class _Grant implements AuthorizedRequest {
  @override
  String get bearerToken => 'isolated-image-fixture';
  @override
  bool get isCurrent => true;
  @override
  void expireSession() {}
  @override
  void release() {}
}

const _path = '/api/v1/menu/23/images';

Map<String, Object> _gallery({String? fileUrl}) {
  Map<String, Object> file(String variant) => {
    'url': fileUrl ?? '$_path/42/file?variant=$variant',
    'bytes': bowlPng.length,
    'width': 120,
    'height': 90,
  };
  return {
    'images': [
      {
        'id': 42,
        'menu_item_id': 23,
        'mime_type': 'image/png',
        'alt_text': '',
        'is_cover': true,
        'position': 1,
        'revision': 2,
        'created_at': '2030-01-01T11:00:00Z',
        'updated_at': '2030-01-01T12:00:00Z',
        'full': file('full'),
        'thumbnail': file('thumbnail'),
      },
    ],
  };
}

MenuImagesRepository _repository(
  FakeTransport transport, {
  bool orderTaker = true,
}) {
  final api = ApiClient.withTestAdapter(
    config: ApiConfig(),
    authorize: (_) => _Grant(),
    authorizeMenu: (_) => orderTaker ? _Grant() : null,
    adapter: transport,
    reportFailure: (_, _) {},
  );
  final repo = MenuImagesRepository(
    api,
    ApiConfig(),
    () async => NetworkLink.available,
  );
  addTearDown(repo.close);
  addTearDown(api.close);
  return repo;
}

Matcher _failure(FailureKind kind) =>
    isA<AppFailure>().having((error) => error.kind, 'kind', kind);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'an uncertain upload requires a successful gallery read before a new write',
    () async {
      var writes = 0;
      var reads = 0;
      final transport = FakeTransport((request) {
        if (request.method == 'GET') {
          return ++reads == 1
              ? backendError(500, 'SERVER_ERROR')
              : success(_gallery());
        }
        return ++writes == 1
            ? backendError(500, 'SERVER_ERROR')
            : success(_gallery(), status: 201);
      });
      final repo = _repository(transport);
      final photo = (
        name: 'fixture.png',
        mimeType: 'image/png',
        bytes: bowlPng,
      );
      Future<List<MenuImage>> upload() => repo.upload(23, [photo], (_, _) {});

      await expectLater(upload(), throwsA(_failure(FailureKind.server)));
      await expectLater(upload(), throwsA(_failure(FailureKind.conflict)));
      await expectLater(
        repo.gallery(23),
        throwsA(_failure(FailureKind.server)),
      );
      await expectLater(upload(), throwsA(_failure(FailureKind.conflict)));
      await repo.gallery(23);
      expect(await upload(), hasLength(1));
      expect(transport.requests.map((request) => request.method), [
        'POST',
        'GET',
        'GET',
        'POST',
      ]);
    },
  );

  test('gallery and all six image writes use Lite paths, body fields and authorization', () async {
    final transport = FakeTransport(
      (request) => success(
        _gallery(),
        status: request.method == 'POST' && request.uri.path == _path
            ? 201
            : 200,
      ),
    );
    final repo = _repository(transport);
    final image = (await repo.gallery(23)).single;
    final photo = (name: 'fixture.png', mimeType: 'image/png', bytes: bowlPng);
    await repo.upload(23, [photo, photo], (_, _) {});
    await repo.editAlt(image, 'Bowl');
    await repo.replace(image, photo, (_, _) {});
    await repo.delete(image);
    await repo.cover(image);
    await repo.reorder(23, [image]);
    expect(
      transport.requests.map((request) => (request.method, request.uri.path)),
      [
        ('GET', _path),
        ('POST', _path),
        ('PATCH', '$_path/42'),
        ('POST', '$_path/42/replace'),
        ('DELETE', '$_path/42'),
        ('PATCH', '$_path/42/cover'),
        ('PATCH', '$_path/reorder'),
      ],
    );
    expect(
      RegExp(r'name="images\[\]"').allMatches(transport.requestBodies[1]!),
      hasLength(2),
    );
    expect(transport.requestBodies[3], contains('name="image"'));
    expect(transport.requestBodies[3], contains('name="revision"'));
    expect(jsonDecode(transport.requestBodies[2]!), {
      'revision': 2,
      'alt_text': 'Bowl',
    });
    expect(jsonDecode(transport.requestBodies[4]!), {'revision': 2});
    expect(jsonDecode(transport.requestBodies[5]!), {'revision': 2});
    expect(jsonDecode(transport.requestBodies[6]!), {
      'images': [
        {'id': 42, 'revision': 2},
      ],
    });
    expect(
      transport.requests.every(
        (request) => request.headers.containsKey('Authorization'),
      ),
      isTrue,
    );
  });

  test(
    'Chef can fetch protected thumbnails, revalidate a 304 and cannot mutate',
    () async {
      final transport = FakeTransport((request) {
        if (!request.uri.path.endsWith('/file')) return success(_gallery());
        expect(request.uri.queryParameters, {'variant': 'thumbnail'});
        expect(request.headers['Authorization'], isNotNull);
        if (request.headers['If-None-Match'] != null) {
          return ResponseBody.fromString('', 304);
        }
        return ResponseBody.fromBytes(
          bowlPng,
          200,
          headers: {
            'content-type': ['image/png'],
            'etag': ['"fixture-etag"'],
          },
        );
      });
      final repo = _repository(transport, orderTaker: false);
      final image = (await repo.gallery(23)).single;
      final target = (image: image, variant: MenuImageVariant.thumbnail);
      final left = repo.download(target);
      final right = repo.download(target);
      expect(identical(left, right), isTrue);
      expect(await left, bowlPng);
      expect(await repo.download(target), bowlPng);
      expect(
        transport.requests.last.headers['If-None-Match'],
        '"fixture-etag"',
      );
      await expectLater(
        repo.delete(image),
        throwsA(_failure(FailureKind.unauthorized)),
      );
      expect(transport.requests, hasLength(3));
    },
  );

  test(
    'foreign URLs are rejected before a bearer request and 409 is not retried',
    () async {
      final transport = FakeTransport(
        (request) => request.method == 'GET'
            ? success(_gallery(fileUrl: 'https://example.invalid/image.png'))
            : backendError(409, 'STALE_REVISION'),
      );
      final repo = _repository(transport);
      final image = (await repo.gallery(23)).single;
      await expectLater(
        repo.download((image: image, variant: MenuImageVariant.full)),
        throwsA(_failure(FailureKind.invalidDestination)),
      );
      expect(transport.requests, hasLength(1));
      await expectLater(
        repo.cover(image),
        throwsA(_failure(FailureKind.staleRevision)),
      );
      expect(transport.requests, hasLength(2));
    },
  );
}
