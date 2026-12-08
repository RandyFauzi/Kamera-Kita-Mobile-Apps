import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/admin_parent_accounts.dart';
import 'package:kamerakita_mobile/clip_review.dart';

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
    ArchiveSession.clear();
  });

  test('Non-admin or unauthenticated access is strictly blocked without leaking',
      () async {
    ArchiveSession.clear();
    await expectLater(
      AdminAccountRepository.fetchParentAccounts(),
      throwsA(isA<AdminAccessDeniedException>()),
    );

    final dio = Dio(BaseOptions(baseUrl: 'http://example.test/api'));
    dio.httpClientAdapter = _FakeAdapter((_) async {
      return ResponseBody.fromString('{"message":"Forbidden"}', 403);
    });
    ArchiveSession.client = dio;
    ArchiveSession.role = 'contributor';

    await expectLater(
      AdminAccountRepository.fetchParentAccounts(),
      throwsA(isA<AdminAccessDeniedException>()),
    );
  });

  test('403 from backend clears ArchiveSession and rejects cleanly', () async {
    final dio = Dio(BaseOptions(baseUrl: 'http://example.test/api'));
    dio.httpClientAdapter = _FakeAdapter((_) async {
      return ResponseBody.fromString('{"message":"Forbidden"}', 403);
    });
    ArchiveSession.client = dio;
    ArchiveSession.role = 'admin';

    await expectLater(
      AdminAccountRepository.fetchParentAccounts(),
      throwsA(isA<AdminAccessDeniedException>()),
    );
    expect(ArchiveSession.client, isNull);
    expect(ArchiveSession.role, isNull);
  });

  testWidgets(
      'AdminParentAccountsScreen shows read-only parent and sub-accounts for Admin and locks cleanly',
      (tester) async {
    final dio = Dio(BaseOptions(baseUrl: 'http://example.test/api'));
    dio.httpClientAdapter = _FakeAdapter((options) async {
      if (options.path == '/mobile/admin/parent-accounts') {
        return ResponseBody.fromString(
          jsonEncode({
            'parent_accounts': [
              {
                'id': 'p-1',
                'name': 'Studio Nusantara',
                'email': 'induk@nusantara.id',
                'organization': 'Mitra Jakarta',
                'status': 'active',
                'sub_accounts': [
                  {
                    'id': 's-1',
                    'name': 'Budi Operator',
                    'email': 'budi@nusantara.id',
                    'role': 'contributor',
                    'status': 'active',
                    'total_clips': 12,
                    'approved_hours': 4.5,
                  },
                ],
              },
            ],
          }),
          200,
          headers: {
            Headers.contentTypeHeader: ['application/json'],
          },
        );
      }
      return ResponseBody.fromString('{}', 404);
    });

    ArchiveSession.client = dio;
    ArchiveSession.role = 'admin';

    await tester.pumpWidget(
      const MaterialApp(home: AdminParentAccountsScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Mode Inspeksi Read-Only'), findsOneWidget);
    expect(find.text('Studio Nusantara'), findsOneWidget);
    expect(find.text('Sub-Akun (1)'), findsOneWidget);
    expect(find.text('Budi Operator'), findsOneWidget);
    expect(find.text('12 klip'), findsOneWidget);

    // Lock admin session clears state and returns to admin gate
    await tester.tap(find.byIcon(Icons.lock_outline_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Akses Khusus Admin (Read-Only)'), findsOneWidget);
    expect(find.text('Studio Nusantara'), findsNothing);
    expect(ArchiveSession.client, isNull);
  });
}
