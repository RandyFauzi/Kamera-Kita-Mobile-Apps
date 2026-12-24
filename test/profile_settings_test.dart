import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/glass_bottom_nav.dart';
import 'package:kamerakita_mobile/main.dart';
import 'package:kamerakita_mobile/profile_settings.dart';

void main() {
  testWidgets('Profil tab opens SettingsScreen via GlassBottomNavBar', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 780);
    addTearDown(tester.view.reset);
    const channel = MethodChannel('kamerakita.ai/camera_sensor');
    final openPilotArgs = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'openPilot') {
        openPilotArgs.add(call.arguments);
      }
      return switch (call.method) {
        'history' => <Object>[],
        'appVersion' => '1.0.0 (1)',
        _ => null,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const KameraKitaApp());
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(GlassBottomNavBar),
        matching: find.text('Profil'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pengaturan'));
    await tester.pumpAndSettle();

    final settingsList = find
        .descendant(
          of: find.byType(Scaffold).last,
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Aplikasi & Keamanan'),
      200,
      scrollable: settingsList,
    );
    expect(find.text('Aplikasi & Keamanan'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Versi KameraKita AI · Schema V3.2'),
      200,
      scrollable: settingsList,
    );
    expect(find.text('Versi KameraKita AI · Schema V3.2'), findsOneWidget);

    await tester.tap(find.text('Portal Admin KameraKita'));
    await tester.pumpAndSettle();
    expect(openPilotArgs, ['https://mobile.kamerakita.com/admin']);
  });

  testWidgets('ProfileTab opens settings and account placeholders safely', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 780);
    addTearDown(tester.view.reset);
    const channel = MethodChannel('kamerakita.ai/camera_sensor');
    final calls = <String>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'history' => <Object>[],
        'appVersion' => '1.0.0 (1)',
        _ => null,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const MaterialApp(home: ProfileTab()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pengaturan'));
    await tester.pumpAndSettle();

    expect(find.text('Tim rekaman'), findsOneWidget);
    await tester.tap(find.text('Info Pribadi'));
    await tester.pumpAndSettle();
    expect(find.text('Nama Depan'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    final settingsList = find
        .descendant(
          of: find.byType(Scaffold).last,
          matching: find.byType(Scrollable),
        )
        .first;
    final scrollState = tester.state<ScrollableState>(settingsList);
    scrollState.position.jumpTo(scrollState.position.maxScrollExtent);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hapus Akun'));
    await tester.pumpAndSettle();
    expect(
      find.text('Fitur ini belum tersedia di versi aplikasi ini.'),
      findsOneWidget,
    );
    expect(calls, everyElement(isIn(['appVersion'])));

    await tester.tap(find.text('Tutup'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Versi 1.0.0 (1)'),
      200,
      scrollable: settingsList,
    );
    expect(find.text('Versi 1.0.0 (1)'), findsOneWidget);
  });

  testWidgets('Profil portal button opens /admin URL', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 780);
    addTearDown(tester.view.reset);
    const channel = MethodChannel('kamerakita.ai/camera_sensor');
    final openPilotArgs = <Object?>[];
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'openPilot') {
        openPilotArgs.add(call.arguments);
      }
      return switch (call.method) {
        'history' => <Object>[],
        'appVersion' => '1.0.0 (1)',
        _ => null,
      };
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    await tester.pumpWidget(const KameraKitaApp());
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(GlassBottomNavBar),
        matching: find.text('Profil'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Portal Admin KameraKita'));
    await tester.pumpAndSettle();

    expect(openPilotArgs, ['https://mobile.kamerakita.com/admin']);
  });
}
