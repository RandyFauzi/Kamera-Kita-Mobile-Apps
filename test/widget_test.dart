import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/glass_bottom_nav.dart';
import 'package:kamerakita_mobile/main.dart';
import 'package:kamerakita_mobile/recording.dart';

void main() {
  testWidgets('Stop remains available after rotating to portrait', (
    tester,
  ) async {
    var taps = 0;
    Future<void> render(bool recording, bool landscape, bool busy) =>
        tester.pumpWidget(
          MaterialApp(
            home: RecordingButton(
              ready: true,
              recording: recording,
              landscape: landscape,
              busy: busy,
              onPressed: () => taps++,
            ),
          ),
        );
    await render(false, false, false);
    await tester.tap(find.text('Rekam'));
    expect(taps, 0);
    await render(true, false, false);
    await tester.tap(find.text('Stop'));
    expect(taps, 1);
    await render(true, false, true);
    await tester.tap(find.text('Stop'));
    expect(taps, 1);
  });

  testWidgets('History loads a saved clip and plays the selected ID', (
    tester,
  ) async {
    const channel = MethodChannel('kamerakita.ai/camera_sensor');
    final messenger = tester.binding.defaultBinaryMessenger;
    String? played;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'history') {
        return [
          {'id': 'clip-1', 'time': 1770000000000},
        ];
      }
      if (call.method == 'play') played = call.arguments['id'] as String;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(const MaterialApp(home: RecordingHistory()));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ListTile));
    expect(played, 'clip-1');
  });

  testWidgets(
    'MainScreen renders glassmorphic bottom bar in portrait and switches tabs',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const channel = MethodChannel('kamerakita.ai/camera_sensor');
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'history') return <dynamic>[];
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      await tester.pumpWidget(const KameraKitaApp());
      await tester.pumpAndSettle();

      expect(find.byType(GlassBottomNavBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Tugas Hari Ini'), findsOneWidget);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Total keseluruhan'), findsOneWidget);
      expect(find.text('Skor perekaman'), findsOneWidget);
    },
  );
}
