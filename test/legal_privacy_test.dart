import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/language_settings.dart';
import 'package:kamerakita_mobile/legal_privacy.dart';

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
    legalConsentNotifier.value = const LegalConsentState();
  });

  testWidgets('SettingsScreen opens TermsOfUseScreen and accepts terms', (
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

    expect(find.text('Ketentuan penggunaan'), findsOneWidget);
    expect(find.text('Belum disetujui · v1.0'), findsOneWidget);

    await tester.tap(find.text('Ketentuan penggunaan'));
    await tester.pumpAndSettle();

    expect(find.text('Belum disetujui.'), findsOneWidget);
    expect(find.text('Versi saat ini: 1.0'), findsOneWidget);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Setujui Ketentuan'));
    await tester.pumpAndSettle();

    expect(legalConsentNotifier.value.termsAccepted, isTrue);
    expect(find.text('Ketentuan telah disetujui.'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Disetujui · v1.0'), findsOneWidget);
  });

  testWidgets('SettingsScreen opens PrivacyChoicesScreen and saves 3 consents',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          onOpenHistory: () {},
          onOpenPortal: () {},
        ),
      ),
    );

    await tester.tap(find.text('Pilihan privasi'));
    await tester.pumpAndSettle();

    expect(
      find.text('Anda akan ditanya sebelum rekaman pertama.'),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(
      find.text('3. Pemrosesan & Anonimisasi Dataset AI'),
      200,
    );
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byType(Switch).at(i));
    }
    await tester.pumpAndSettle();

    await tester.tap(find.text('Simpan Pilihan Privasi'));
    await tester.pumpAndSettle();

    expect(legalConsentNotifier.value.allPrivacyConsentsGranted, isTrue);

    await tester.scrollUntilVisible(find.byIcon(Icons.arrow_back_rounded), -200);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.text('3 dari 3 persetujuan aktif'), findsOneWidget);
  });

  test('LegalRepository syncs GET and PATCH /mobile/preferences/legal', () async {
    Map<String, dynamic>? patchedBody;
    final dio = Dio(BaseOptions(baseUrl: 'http://example.test/api'));
    dio.httpClientAdapter = _FakeAdapter((options) async {
      if (options.method == 'GET' &&
          options.path == '/mobile/preferences/legal') {
        return ResponseBody.fromString(
          jsonEncode({
            'terms_accepted': true,
            'terms_version': '1.0',
            'consent_video_and_imu': true,
            'consent_audio_narration': true,
            'consent_ai_dataset': false,
          }),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      if (options.method == 'PATCH' &&
          options.path == '/mobile/preferences/legal') {
        patchedBody = Map<String, dynamic>.from(options.data as Map);
        return ResponseBody.fromString(
          jsonEncode(patchedBody),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      return ResponseBody.fromString('{}', 404);
    });

    await LegalRepository.fetchConsentStatus(client: dio);
    expect(legalConsentNotifier.value.termsAccepted, isTrue);
    expect(legalConsentNotifier.value.privacyConsentCount, 2);

    final next = legalConsentNotifier.value.copyWith(consentAiDataset: true);
    await LegalRepository.saveConsentState(next, client: dio);
    expect(patchedBody?['consent_ai_dataset'], isTrue);
    expect(patchedBody?['terms_accepted'], isTrue);
  });
}
