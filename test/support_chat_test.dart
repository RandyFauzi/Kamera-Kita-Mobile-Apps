import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/language_settings.dart';
import 'package:kamerakita_mobile/support_chat.dart';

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
  testWidgets(
      'SettingsScreen opens SupportChatScreen, sends message, and switches to Help Center',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          onOpenHistory: () {},
          onOpenPortal: () {},
        ),
      ),
    );

    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bantuan & Support'));
    await tester.pumpAndSettle();

    expect(find.text('Ada Pertanyaan? Bicara dengan kami!'), findsOneWidget);
    expect(find.text('Support KameraKita AI sedang online'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Kendala IMU saya gagal');
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Kendala IMU saya gagal'), findsOneWidget);
    expect(find.textContaining('Cek ulang IMU'), findsOneWidget);

    await tester.tap(find.text('Pusat bantuan'));
    await tester.pumpAndSettle();

    expect(find.textContaining('1080p landscape'), findsOneWidget);
  });

  test('SupportRepository syncs GET and POST /mobile/support/messages', () async {
    String? sentText;
    final dio = Dio(BaseOptions(baseUrl: 'http://example.test/api'));
    dio.httpClientAdapter = _FakeAdapter((options) async {
      if (options.method == 'GET' &&
          options.path == '/mobile/support/messages') {
        return ResponseBody.fromString(
          jsonEncode([
            {'id': '1', 'message': 'Halo dari server', 'sender': 'support'},
          ]),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      if (options.method == 'POST' &&
          options.path == '/mobile/support/messages') {
        final body = options.data as Map<String, dynamic>;
        sentText = body['message'] as String?;
        return ResponseBody.fromString(
          jsonEncode({'reply': 'Tim QC akan memeriksa klip Anda.'}),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      return ResponseBody.fromString('{}', 404);
    });

    final fetched = await SupportRepository.fetchMessages(client: dio);
    expect(fetched.last.text, 'Halo dari server');

    final updated = await SupportRepository.sendMessage(
      'Cek status klip #12',
      client: dio,
    );
    expect(sentText, 'Cek status klip #12');
    expect(updated.last.text, 'Tim QC akan memeriksa klip Anda.');
  });
}
