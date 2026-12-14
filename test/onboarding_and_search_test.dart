import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/api_client.dart';
import 'package:kamerakita_mobile/auth_screen.dart';
import 'package:kamerakita_mobile/main.dart';
import 'package:kamerakita_mobile/onboarding_screen.dart';

void main() {
  tearDown(() {
    ApiClient.instance.clearSession();
  });

  testWidgets('OnboardingScreen renders slides and opens AuthScreen', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: OnboardingScreen()));

    expect(find.text('Welcome to KameraKita'), findsOneWidget);
    expect(find.text('Daftar'), findsOneWidget);
    expect(find.text('Masuk sekarang'), findsOneWidget);

    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text('Rekam aktivitas dan bantu AI belajar!'), findsOneWidget);

    await tester.tap(find.text('Masuk sekarang'));
    await tester.pumpAndSettle();
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.text('Masuk ke KameraKita'), findsOneWidget);
  });

  testWidgets('KameraKitaApp gates on auth token and reacts to login/logout', (
    tester,
  ) async {
    ApiClient.instance.clearSession();
    await tester.pumpWidget(const KameraKitaApp(requireAuth: true));
    await tester.pump();

    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.byType(MainScreen), findsNothing);

    ApiClient.instance.tokenNotifier.value = 'demo-token';
    await tester.pumpAndSettle();
    expect(find.byType(MainScreen), findsOneWidget);

    ApiClient.instance.clearSession();
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsOneWidget);
  });

  testWidgets('CaptureTasks filters by search query and category chip', (
    tester,
  ) async {
    await tester.pumpWidget(const KameraKitaApp());
    await tester.pumpAndSettle();

    expect(find.text('Home repair'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Sewing');
    await tester.pump();

    expect(find.widgetWithText(InkWell, 'Sewing'), findsOneWidget);
    expect(find.text('Home repair'), findsNothing);

    await tester.enterText(find.byType(TextField), 'TidakAdaSamaSekali');
    await tester.pump();
    expect(find.text('Tugas tidak ditemukan'), findsOneWidget);

    await tester.tap(find.text('Reset pencarian'));
    await tester.pump();
    expect(find.text('Home repair'), findsOneWidget);
  });
}
