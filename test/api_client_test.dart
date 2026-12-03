import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/api_client.dart';

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }
}

void main() {
  tearDown(() {
    ApiClient.instance.clearSession();
  });

  test('validateBaseUrl enforces HTTPS for non-local hosts', () {
    expect(() => ApiClient.validateBaseUrl('https://api.kamerakita.id/api'), returnsNormally);
    expect(() => ApiClient.validateBaseUrl('http://127.0.0.1:8000/api'), returnsNormally);
    expect(() => ApiClient.validateBaseUrl('http://10.0.2.2:8000/api'), returnsNormally);
    expect(() => ApiClient.validateBaseUrl('http://example.com/api'), throwsStateError);
  });

  test('login stores token, attaches Bearer header, and clears on 401/logout', () async {
    final headersSeen = <String?>[];
    final dio = ApiClient.instance.dio;
    final originalAdapter = dio.httpClientAdapter;
    addTearDown(() => dio.httpClientAdapter = originalAdapter);

    dio.httpClientAdapter = _FakeAdapter((options) async {
      headersSeen.add(options.headers['Authorization']?.toString());
      if (options.path == '/mobile/login') {
        return ResponseBody.fromString(
          jsonEncode({
            'token': 'tok-123',
            'user': {'id': 1, 'name': 'Pilot', 'email': 'pilot@example.com'},
          }),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      if (options.path == '/mobile/me') {
        return ResponseBody.fromString(
          jsonEncode({'user': {'id': 1}}),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      if (options.path == '/mobile/expired') {
        return ResponseBody.fromString(
          jsonEncode({'message': 'Unauthenticated'}),
          401,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      return ResponseBody.fromString('', 204);
    });

    await ApiClient.instance.login('pilot@example.com', 'secret');
    expect(ApiClient.instance.isAuthenticated, isTrue);
    expect(ApiClient.instance.token, 'tok-123');
    expect(ApiClient.instance.currentUser?['email'], 'pilot@example.com');

    await dio.get<dynamic>('/mobile/me');
    expect(headersSeen.last, 'Bearer tok-123');

    await expectLater(dio.get<dynamic>('/mobile/expired'), throwsA(isA<DioException>()));
    expect(ApiClient.instance.isAuthenticated, isFalse);
    expect(ApiClient.instance.token, isNull);
  });
}
