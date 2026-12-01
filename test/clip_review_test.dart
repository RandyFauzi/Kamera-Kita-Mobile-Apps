import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/clip_review.dart';
import 'package:kamerakita_mobile/task_metadata.dart';

void main() {
  testWidgets('Persiapan menolak Quebec dan menyimpan aktivitas yang valid', (
    tester,
  ) async {
    const channel = MethodChannel('kamerakita.ai/camera_sensor');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      channel,
      (call) async => {'CA': 'Canada', 'ID': 'Indonesia'},
    );
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    for (final code in ['CA', 'ID']) {
      Map<String, dynamic>? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TaskForm(
                        initial: {
                          'country_code': code,
                          'region': code == 'CA' ? 'Quebec' : '',
                          'task_name': 'Woodworking',
                          'category': 'Repairs and DIY',
                          'workplace_type': 'Workshop',
                          'recorder_role': 'Carpenter',
                        },
                      ),
                    ),
                  );
                },
                child: const Text('Pilih tugas'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Pilih tugas'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Simpan metadata'));
      await tester.tap(find.text('Simpan metadata'));
      await tester.pumpAndSettle();
      if (code == 'CA') {
        expect(find.text('Quebec dikecualikan oleh brief.'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      } else {
        expect(result?['task_name'], 'Woodworking');
        expect(result?['country'], 'Indonesia');
      }
    }
  });
  final specs = {
    'container': 'video/mp4',
    'width': 1080,
    'height': 1920,
    'duration_ms': 60000,
    'cfr': true,
  };
  test('QC accepts both orientations and inclusive duration limits', () {
    expect(technicalChecks(specs).values, everyElement(true));
    expect(
      technicalChecks({
        ...specs,
        'width': 1920,
        'height': 1080,
        'duration_ms': 1200000,
      }).values,
      everyElement(true),
    );
    for (final ms in [59999, 1200001]) {
      expect(
        technicalChecks({...specs, 'duration_ms': ms})['Durasi 1–20 menit'],
        false,
      );
    }
  });
  test('Nominal FPS cannot pass failed cadence or missing spec', () {
    expect(
      technicalChecks({
        ...specs,
        'fps': 30,
        'cfr': false,
      })['30 atau 60 FPS konstan'],
      false,
    );
    expect(technicalChecks({}).values, everyElement(false));
  });
  test('Catalog includes all six groups and restricted regions', () {
    expect(activities.length, 6);
    expect(excludedCountries.contains('ID'), false);
    expect(excludedCountries.contains('CA'), false);
    expect(canadaRegions, contains('Quebec'));
    expect(
      excludedCountries,
      containsAll(['GB', 'KR', 'HK', 'MO', 'NO', 'FR']),
    );
  });
}
