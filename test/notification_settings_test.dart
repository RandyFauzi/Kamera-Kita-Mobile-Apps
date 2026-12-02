import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/language_settings.dart';
import 'package:kamerakita_mobile/notification_settings.dart';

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
    notificationPreferencesNotifier.value = const NotificationPreferences();
  });

  testWidgets(
      'SettingsScreen opens Notifikasi page and toggles update active count',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          onOpenHistory: () {},
          onOpenPortal: () {},
        ),
      ),
    );

    expect(find.text('Notifikasi'), findsOneWidget);
    expect(find.text('5 dari 7 saluran aktif'), findsOneWidget);

    await tester.tap(find.text('Notifikasi'));
    await tester.pumpAndSettle();

    expect(find.text('Notifikasi Push'), findsOneWidget);
    expect(find.text('Pembaruan Tugas & QC'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);

    // Toggle first switch off (Pembaruan Tugas & QC)
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    expect(notificationPreferencesNotifier.value.pushTaskAndQc, isFalse);

    await tester.scrollUntilVisible(find.text('SMS / WhatsApp'), 200);
    expect(find.text('SMS / WhatsApp'), findsOneWidget);

    // Scroll back to top and navigate back
    await tester.scrollUntilVisible(find.byIcon(Icons.arrow_back_rounded), -200);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();

    expect(find.text('4 dari 7 saluran aktif'), findsOneWidget);
  });

  test('NotificationRepository syncs GET and PATCH /mobile/preferences/notifications',
      () async {
    Map<String, dynamic>? patchedBody;
    final dio = Dio(BaseOptions(baseUrl: 'http://example.test/api'));
    dio.httpClientAdapter = _FakeAdapter((options) async {
      if (options.method == 'GET' &&
          options.path == '/mobile/preferences/notifications') {
        return ResponseBody.fromString(
          jsonEncode({
            'push_task_and_qc': false,
            'sms_urgent_alerts': true,
          }),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      if (options.method == 'PATCH' &&
          options.path == '/mobile/preferences/notifications') {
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

    await NotificationRepository.fetchPreferences(client: dio);
    expect(notificationPreferencesNotifier.value.pushTaskAndQc, isFalse);
    expect(notificationPreferencesNotifier.value.smsUrgentAlerts, isTrue);

    final next = notificationPreferencesNotifier.value.copyWith(
      emailCommunityNews: true,
    );
    await NotificationRepository.updatePreferences(next, client: dio);
    expect(patchedBody?['email_community_news'], isTrue);
    expect(patchedBody?['sms_urgent_alerts'], isTrue);
  });
}
