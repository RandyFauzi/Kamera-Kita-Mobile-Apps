import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/language_settings.dart';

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
  setUp(() {
    appLanguageNotifier.value = supportedAppLanguages.first;
  });

  testWidgets('SettingsScreen opens Pilih Bahasa sheet, searches, and updates language', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          onOpenHistory: () {},
          onOpenPortal: () {},
        ),
      ),
    );

    expect(find.text('Bahasa'), findsOneWidget);
    expect(find.textContaining('Bahasa Indonesia'), findsOneWidget);

    await tester.tap(find.text('Bahasa'));
    await tester.pumpAndSettle();

    expect(find.text('Pilih Bahasa'), findsOneWidget);
    expect(find.text('Bahasa Indonesia'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Eng');
    await tester.pumpAndSettle();

    expect(find.text('English'), findsOneWidget);
    expect(find.text('Español'), findsNothing);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(appLanguageNotifier.value.code, 'en');
    expect(find.textContaining('English'), findsOneWidget);
  });

  test('LanguageRepository syncs GET and PATCH /mobile/preferences/language', () async {
    String? patchedLang;
    final dio = Dio(BaseOptions(baseUrl: 'http://example.test/api'));
    dio.httpClientAdapter = _FakeAdapter((options) async {
      if (options.method == 'GET' &&
          options.path == '/mobile/preferences/language') {
        return ResponseBody.fromString(
          jsonEncode({'language': 'es'}),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      if (options.method == 'PATCH' &&
          options.path == '/mobile/preferences/language') {
        final body = options.data as Map<String, dynamic>;
        patchedLang = body['language'] as String?;
        return ResponseBody.fromString(
          jsonEncode({'language': patchedLang}),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      return ResponseBody.fromString('{}', 404);
    });

    await LanguageRepository.fetchPreferredLanguage(client: dio);
    expect(appLanguageNotifier.value.code, 'es');

    final japaneseOrId = LanguageRepository.findByCode('id')!;
    await LanguageRepository.selectLanguage(japaneseOrId, client: dio);
    expect(patchedLang, 'id');
    expect(appLanguageNotifier.value.code, 'id');
  });
}
