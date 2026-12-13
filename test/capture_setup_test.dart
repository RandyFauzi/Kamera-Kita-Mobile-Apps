import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/capture_setup.dart';
import 'package:kamerakita_mobile/contributor_profile.dart';
import 'package:kamerakita_mobile/recording.dart';

void main() {
  testWidgets(
    'Task and SOP gate the camera and a saved clip opens its result',
    (tester) async {
      ContributorProfileRepository.notifier.value =
          const ContributorProfile.empty();
      await tester.binding.setSurfaceSize(const Size(800, 1150));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const channel = MethodChannel('kamerakita.ai/camera_sensor');
      final calls = <String>[];
      var gyro = false;
      final dir = Directory.systemTemp.createTempSync('capture-setup-');
      addTearDown(() => dir.delete(recursive: true));
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        return switch (call.method) {
          'imuStatus' => {'accelerometer': true, 'gyroscope': gyro},
          'countries' => {'ID': 'Indonesia'},
          'history' => [
            {
              'id': 'test-clip',
              'time': DateTime.now().millisecondsSinceEpoch,
              'directory': dir.path,
              'task': 'Woodworking',
              'duration_ms': 65000,
              'uploaded': false,
            },
          ],
          'inspect' => {
            'duration_ms': 65000,
            'width': 1920,
            'height': 1080,
            'container': 'video/mp4',
            'cfr': true,
          },
          _ => null,
        };
      });
      const events = MethodChannel('kamerakita.ai/orientation');
      messenger.setMockMethodCallHandler(events, (_) async => null);
      addTearDown(() {
        messenger.setMockMethodCallHandler(channel, null);
        messenger.setMockMethodCallHandler(events, null);
      });
      await tester.pumpWidget(const MaterialApp(home: CaptureTasks()));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await tester.ensureVisible(find.text('Woodworking'));
      await tester.tap(find.text('Woodworking'));
      await tester.pumpAndSettle();
      expect(find.text('Mulai Rekam'), findsOneWidget);
      await tester.ensureVisible(find.text('Mulai Rekam'));
      await tester.tap(find.text('Mulai Rekam'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Negara perekaman'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Indonesia').last);
      await tester.pumpAndSettle();
      for (final (index, value) in ['Workshop', 'Carpenter'].indexed) {
        final field = find.byType(TextFormField).at(index);
        await tester.ensureVisible(field);
        await tester.enterText(field, value);
      }
      await tester.ensureVisible(find.text('Simpan & Lanjut'));
      await tester.tap(find.text('Simpan & Lanjut'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Saya mengerti'));
      await tester.tap(find.text('Saya mengerti'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Lanjut'));
      await tester.tap(find.text('Lanjut'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Saya siap'));
      await tester.tap(find.text('Saya siap'));
      await tester.pumpAndSettle();
      expect(find.text('Berhenti pada'), findsOneWidget);
      await tester.ensureVisible(find.text('Mulai'));
      await tester.tap(find.text('Mulai'));
      await tester.pumpAndSettle();
      expect(find.text('SOP sebelum rekam'), findsOneWidget);
      expect(find.text('Buka kamera'), findsNothing);
      expect(calls, isNot(contains('startCamera')));
      gyro = true;
      await tester.ensureVisible(find.text('Cek ulang IMU'));
      await tester.tap(find.text('Cek ulang IMU'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Buka kamera'));
      await tester.tap(find.text('Buka kamera'));
      await tester.pumpAndSettle();
      expect(find.byType(RecordTab), findsOneWidget);
      Navigator.of(tester.element(find.byType(RecordTab)))
          .pop({'id': 'test-clip', 'directory': dir.path});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(RecordingHistory), findsOneWidget);
      expect(find.text('Rekaman tersimpan · Siap diunggah'), findsOneWidget);
    },
  );
}
