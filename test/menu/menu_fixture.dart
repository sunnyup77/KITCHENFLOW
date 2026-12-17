import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kitchenflow/app/kitchenflow_app.dart';
import 'package:kitchenflow/core/network/api_client.dart';
import 'package:kitchenflow/core/network/api_client_provider.dart';
import 'package:kitchenflow/core/network/foodsetu_endpoint.dart';
import 'package:kitchenflow/core/session/connectivity_state.dart';
import 'package:kitchenflow/core/session/network_link_provider.dart';
import 'package:kitchenflow/core/session/session_controller.dart';
import 'package:kitchenflow/core/session/session_store.dart';

import '../core/fake_session_store.dart';
import '../core/fake_transport.dart';

Map<String, Object> menuRow(int id, String name, int price, int active) => {
  'id': id,
  'name': name,
  'price_paise': price,
  'active': active,
  'created_at': '2026-12-15T00:00:00Z',
};

List<Map<String, Object>> sampleMenu() => [
  menuRow(4, 'Garden vegetable bowl', 14500, 1),
  menuRow(7, 'Lemon rice', 9500, 1),
  menuRow(9, 'Ginger lime cooler', 6500, 0),
  menuRow(11, 'Roasted masala papad', 3500, 1),
];

class MenuFixtureServer {
  MenuFixtureServer({this.mode = 'menu', List<Map<String, Object>>? rows})
    : _rows = rows ?? sampleMenu() {
    transport = FakeTransport(_respond);
  }

  final String mode;
  late final FakeTransport transport;
  final List<Map<String, Object>> _rows;
  final _hold = Completer<ResponseBody>();
  Completer<ResponseBody>? _nextRead;

  Completer<ResponseBody> holdNextRead() => _nextRead = Completer();

  void finishLoading() {
    if (!_hold.isCompleted) _hold.complete(success(_rows));
  }

  FutureOr<ResponseBody> _respond(RequestOptions request) {
    final path = request.uri.path;
    if (path == '/api/v1/me') {
      return success({
        'id': 1,
        'name': 'Review Staff',
        'mobile': '9000000000',
        'role': 'ORDER_TAKER',
      });
    }
    if (request.method == 'GET' && path == '/api/v1/menu') {
      if (_nextRead case final next?) {
        _nextRead = null;
        return next.future;
      }
      return switch (mode) {
        'loading' => _hold.future,
        'error' => backendError(500, 'SERVER_ERROR'),
        'empty' => success([]),
        _ => success(_rows),
      };
    }
    if (request.method == 'POST' && path == '/api/v1/menu') {
      final body =
          jsonDecode(transport.requestBodies.last!) as Map<String, dynamic>;
      final row = menuRow(
        20 + _rows.length,
        body['name'] as String,
        body['price_paise'] as int,
        1,
      );
      _rows.add(row);
      return success(row, status: 201);
    }
    if (request.method == 'PATCH' && path.startsWith('/api/v1/menu/')) {
      final body =
          jsonDecode(transport.requestBodies.last!) as Map<String, dynamic>;
      final row = _rows.singleWhere(
        (row) => row['id'].toString() == request.uri.pathSegments.last,
      );
      row.addAll(body.cast<String, Object>());
      return success(row);
    }
    return backendError(404, 'NOT_FOUND');
  }
}

Widget menuFixtureApp(
  FakeTransport transport, {
  Set<FoodSetuOperation>? allowedOperations,
  Stream<NetworkLink>? networkLinks,
}) {
  final store = TestStore()
    ..saved = SessionCredential(
      token: 'a' * 64,
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    );
  return ProviderScope(
    overrides: [
      sessionStoreProvider.overrideWithValue(store),
      networkLinkProvider.overrideWith(
        (ref) => networkLinks ?? Stream.value(NetworkLink.available),
      ),
      apiClientProvider.overrideWith((ref) {
        final client = ApiClient.withTestAdapter(
          config: ref.read(apiConfigProvider),
          authorize: ref.read(productionSessionProvider.notifier).authorize,
          authorizeMenu: ref
              .read(productionSessionProvider.notifier)
              .authorizeOrderTaker,
          reportFailure: (_, _) {},
          adapter: transport,
          allowedOperations:
              allowedOperations ??
              const {
                FoodSetuOperation.me,
                FoodSetuOperation.listMenu,
                FoodSetuOperation.createMenuItem,
                FoodSetuOperation.updateMenuItem,
              },
        );
        ref.onDispose(client.close);
        return client;
      }),
    ],
    child: const KitchenFlowApp(),
  );
}
