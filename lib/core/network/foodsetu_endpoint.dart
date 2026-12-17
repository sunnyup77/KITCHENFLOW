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
  updateOrderStatus('PATCH', 'orders/{id}/status', {200}, jsonBody: true),
  listImages('GET', 'menu/{id}/images', {200}),
  uploadImages('POST', 'menu/{id}/images', {201}, multipart: true),
  editImage('PATCH', 'menu/{id}/images/{imageId}', {200}, jsonBody: true),
  deleteImage('DELETE', 'menu/{id}/images/{imageId}', {200}, jsonBody: true),
  replaceImage('POST', 'menu/{id}/images/{imageId}/replace', {
    200,
  }, multipart: true),
  selectImageCover('PATCH', 'menu/{id}/images/{imageId}/cover', {
    200,
  }, jsonBody: true),
  reorderImages('PATCH', 'menu/{id}/images/reorder', {200}, jsonBody: true),
  imageFile('GET', 'menu/{id}/images/{imageId}/file', {200, 304});

  const FoodSetuOperation(
    this.method,
    this.path,
    this.successCodes, {
    this.public = false,
    this.jsonBody = false,
    this.multipart = false,
  });

  final String method;
  final String path;
  final Set<int> successCodes;
  final bool public;
  final bool jsonBody;
  final bool multipart;

  bool get isImage => path.startsWith('menu/{id}/images');

  bool get requiresOrderTaker => switch (this) {
    listMenu ||
    createMenuItem ||
    updateMenuItem ||
    uploadImages ||
    editImage ||
    deleteImage ||
    replaceImage ||
    selectImageCover ||
    reorderImages ||
    createOrder => true,
    _ => false,
  };
}

enum MenuImageVariant { thumbnail, full }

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
  FoodSetuEndpoint(
    this.operation, {
    int? id,
    int? imageId,
    MenuImageVariant? variant,
    OrderFilter? status,
    int? page,
  }) {
    final needsId = operation.path.contains('{id}');
    if (needsId != (id != null) ||
        (id != null && (id < 1 || id > 4294967295))) {
      throw ArgumentError('Invalid path parameters for ${operation.name}.');
    }
    final needsImageId = operation.path.contains('{imageId}');
    if (needsImageId != (imageId != null) ||
        (imageId != null && (imageId < 1 || imageId > 4294967295)) ||
        (operation == FoodSetuOperation.imageFile) != (variant != null)) {
      throw ArgumentError('Invalid image parameters for ${operation.name}.');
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
      if (variant != null) 'variant': variant.name,
    };
    _relativeUri = Uri(
      path: operation.path
          .replaceFirst('{id}', id?.toString() ?? '')
          .replaceFirst('{imageId}', imageId?.toString() ?? ''),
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
