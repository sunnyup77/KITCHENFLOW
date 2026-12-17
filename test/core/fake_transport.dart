import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

final class FakeTransport implements HttpClientAdapter {
  FakeTransport(this.respond);

  final FutureOr<ResponseBody> Function(RequestOptions) respond;
  final requests = <RequestOptions>[];
  final requestBodies = <String?>[];
  bool closed = false;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    requestBodies.add(
      requestStream == null
          ? null
          : await const Utf8Decoder(allowMalformed: true)
                .bind(requestStream)
                .join(),
    );
    return respond(options);
  }

  @override
  void close({bool force = false}) => closed = true;
}

ResponseBody success(Object? data, {int status = 200}) =>
    _envelope(status, true, data, null);

ResponseBody backendError(int status, String code) =>
    _envelope(status, false, null, code);

ResponseBody _envelope(int status, bool ok, Object? data, String? code) =>
    ResponseBody.fromString(
      jsonEncode({
        'success': ok,
        'message': 'Fixture private message',
        'data': data,
        'error_code': code,
      }),
      status,
    );
