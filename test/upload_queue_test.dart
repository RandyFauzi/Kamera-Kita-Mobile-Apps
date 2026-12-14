import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kamerakita_mobile/upload_queue.dart';

void main() {
  test('adaptiveProfile scales chunk size and parallelism for large videos', () {
    const mb = 1024 * 1024;
    expect(UploadQueueManager.adaptiveProfile(40 * mb), (5 * mb, 4));
    expect(UploadQueueManager.adaptiveProfile(250 * mb), (8 * mb, 5));
    expect(UploadQueueManager.adaptiveProfile(1200 * mb), (12 * mb, 6));
  });

  test('formatDioError explains common upload failures clearly', () {
    final socketErr = DioException(
      requestOptions: RequestOptions(path: '/mobile/skilled-trade/clips'),
      error: const SocketException('Software caused connection abort'),
    );
    expect(
      UploadQueueManager.formatDioError(socketErr),
      contains('Koneksi internet terputus'),
    );

    final unauthErr = DioException(
      requestOptions: RequestOptions(path: '/mobile/skilled-trade/clips'),
      response: Response(
        requestOptions: RequestOptions(path: '/mobile/skilled-trade/clips'),
        statusCode: 401,
      ),
    );
    expect(
      UploadQueueManager.formatDioError(unauthErr),
      contains('Sesi login berakhir (401)'),
    );
  });

  test('uploadClip fails cleanly with error message when metadata missing', () async {
    final dir = Directory.systemTemp.createTempSync('upload-queue-');
    addTearDown(() => dir.delete(recursive: true));

    final ok = await UploadQueueManager.instance.uploadClip(
      clipId: 'missing-meta-clip',
      directory: dir.path,
      client: Dio(),
    );

    expect(ok, false);
    final state = UploadQueueManager.instance.stateFor('missing-meta-clip');
    expect(state.phase, ClipUploadPhase.failed);
    expect(state.errorMessage, contains('Metadata tugas tidak ditemukan'));
  });
}
