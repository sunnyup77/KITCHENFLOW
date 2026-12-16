import '../config/api_config.dart';

enum FoodSetuOperation {
  register('POST', 'register', {201}, public: true, jsonBody: true),
  login('POST', 'login', {200}, public: true, jsonBody: true),
  logout('POST', 'logout', {200}),
  me('GET', 'me', {200}),
  listMenu('GET', 'menu', {200}),
  createMenuItem('POST', 'menu', {201}, jsonBody: true),
  updateMenuItem('PATCH', 'menu/{id}', {200}, jsonBody: true),
  createOrder('POST', 'orders', {200, 201}, jsonBody: true),
  listOrders('GET', 'orders', {200}),
  orderDetails('GET', 'orders/{id}', {200}),
  updateOrderStatus('PATCH', 'orders/{id}/status', {200}, jsonBody: true);

  const FoodSetuOperation(
    this.method,
    this.path,
    this.successCodes, {
    this.public = false,
    this.jsonBody = false,
  });

  final String method;
  final String path;
  final Set<int> successCodes;
  final bool public;
  final bool jsonBody;

  bool get isMenu => switch (this) {
    listMenu || createMenuItem || updateMenuItem => true,
    _ => false,
  };
}

enum OrderFilter {
  active('ACTIVE'),
  all('ALL'),
  newOrder('NEW'),
  preparing('PREPARING'),
  ready('READY'),
  completed('COMPLETED'),
  rejected('REJECTED'),
  cancelled('CANCELLED');

  const OrderFilter(this.wireName);

  final String wireName;
}

final class FoodSetuEndpoint {
  FoodSetuEndpoint(this.operation, {int? id, OrderFilter? status, int? page}) {
    final needsId = operation.path.contains('{id}');
    if (needsId != (id != null) ||
        (id != null && (id < 1 || id > 4294967295))) {
      throw ArgumentError('Invalid path parameters for ${operation.name}.');
    }
    if ((status != null || page != null) &&
        operation != FoodSetuOperation.listOrders) {
      throw ArgumentError('Order filters apply only to the order list.');
    }
    if (page != null && (page < 1 || page > 100000)) {
      throw ArgumentError('Order page must be between 1 and 100000.');
    }

    final query = {
      if (status != null) 'status': status.wireName,
      if (page != null) 'page': page.toString(),
    };
    _relativeUri = Uri(
      path: id == null
          ? operation.path
          : operation.path.replaceFirst('{id}', id.toString()),
      queryParameters: query.isEmpty ? null : query,
    );
  }

  final FoodSetuOperation operation;
  late final Uri _relativeUri;

  Uri resolve(ApiConfig config) {
    final destination = config.baseUri.resolveUri(_relativeUri);
    config.requireApprovedDestination(destination);
    return destination;
  }
}
