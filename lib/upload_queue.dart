import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'api_client.dart';
import 'narration.dart';

enum ClipUploadPhase { idle, preparing, uploading, completing, uploaded, failed }

class ClipUploadState {
  const ClipUploadState({
    this.phase = ClipUploadPhase.idle,
    this.progress,
    this.statusText,
    this.errorMessage,
  });

  final ClipUploadPhase phase;
  final double? progress;
  final String? statusText;
  final String? errorMessage;

  final bool getIsBusyPlaceholder = false;
  bool get isBusy =>
      phase == ClipUploadPhase.preparing ||
      phase == ClipUploadPhase.uploading ||
      phase == ClipUploadPhase.completing;
}

class ServerClipStatus {
  const ServerClipStatus({
    required this.clipId,
    required this.qcStatus,
    required this.qcLabel,
    this.reason,
    this.durationSeconds = 0,
  });

  final String clipId;
  final String qcStatus; // approved | revision_requested | rejected | pending
  final String qcLabel;
  final String? reason;
  final double durationSeconds;
}

class ServerClipsSnapshot {
  const ServerClipsSnapshot({
    this.byId = const {},
    this.approvedSeconds = 0,
    this.uploadedSeconds = 0,
    this.rejectedSeconds = 0,
  });

  final Map<String, ServerClipStatus> byId;
  final double approvedSeconds;
  final double uploadedSeconds;
  final double rejectedSeconds;
}

class ServerClipStatusRepository {
  static Future<ServerClipsSnapshot> fetch({Dio? client}) async {
    if ((kIsWeb || !ApiClient.instance.isAuthenticated) && client == null) {
      return const ServerClipsSnapshot();
    }
    try {
      final dio = client ?? ApiClient.instance.dio;
      final res = await dio.get<dynamic>('/mobile/skilled-trade/clips');
      final data = res.data;
      if (data is! Map) return const ServerClipsSnapshot();

      final map = <String, ServerClipStatus>{};
      final rawClips = data['clips'];
      if (rawClips is List) {
        for (final item in rawClips.whereType<Map>()) {
          final id = item['clip_id']?.toString().toLowerCase() ?? '';
          if (id.isEmpty) continue;
          map[id] = ServerClipStatus(
            clipId: id,
            qcStatus: (item['qc_status'] ?? 'pending').toString(),
            qcLabel: (item['qc_label'] ?? 'Menunggu review').toString(),
            reason: item['reason']?.toString(),
            durationSeconds:
                (item['duration_seconds'] as num?)?.toDouble() ?? 0.0,
          );
        }
      }
      final summary = data['summary'] is Map ? data['summary'] as Map : const {};
      return ServerClipsSnapshot(
        byId: map,
        approvedSeconds:
            (summary['approved_seconds'] as num?)?.toDouble() ?? 0.0,
        uploadedSeconds:
            (summary['uploaded_seconds'] as num?)?.toDouble() ?? 0.0,
        rejectedSeconds:
            (summary['rejected_seconds'] as num?)?.toDouble() ?? 0.0,
      );
    } catch (_) {
      return const ServerClipsSnapshot();
    }
  }
}

class UploadQueueManager {
  UploadQueueManager._();

  static final UploadQueueManager instance = UploadQueueManager._();

  static const MethodChannel _channel = MethodChannel(
    'kamerakita.ai/camera_sensor',
  );
  static const int chunkSizeBytes = 2 * 1024 * 1024; // 2 MB

  final ValueNotifier<Map<String, ClipUploadState>> statesNotifier =
      ValueNotifier<Map<String, ClipUploadState>>({});

  final ValueNotifier<int> completedRevision = ValueNotifier<int>(0);

  ClipUploadState stateFor(String clipId) =>
      statesNotifier.value[clipId] ?? const ClipUploadState();

  void _setState(String clipId, ClipUploadState next) {
    statesNotifier.value = {...statesNotifier.value, clipId: next};
  }

  static String formatDioError(Object error) {
    if (error is DioException) {
      final status = error.response?.statusCode;
      final data = error.response?.data;
      if (status == 401) {
        return 'Sesi login berakhir (401). Silakan masuk kembali.';
      }
      if (status == 422 && data is Map && data['message'] is String) {
        return 'Data klip ditolak server: ${data['message']}';
      }
      if (status == 409) {
        return 'Klip ini sudah pernah diunggah dengan berkas berbeda (409).';
      }
      if (status != null && status >= 500) {
        return 'Server sedang bermasalah ($status). Coba lagi nanti.';
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.sendTimeout ||
          error.type == DioExceptionType.receiveTimeout) {
        return 'Koneksi timeout saat mengunggah. Periksa sinyal internet Anda.';
      }
      if (error.error is SocketException) {
        return 'Koneksi internet terputus saat mengunggah. Tekan Coba Lagi.';
      }
      return error.message ?? 'Gagal mengunggah ke server.';
    }
    return error.toString().replaceFirst('Bad state: ', '');
  }

  Future<bool> uploadClip({
    required String clipId,
    required String directory,
    required Dio client,
    Map<String, dynamic>? metadata,
    Map<String, dynamic>? review,
    Map<String, dynamic>? specs,
    String? narrationVersion,
    Map<String, dynamic>? voiceReview,
    List<File>? consentFiles,
    String? localResult,
  }) async {
    if (stateFor(clipId).isBusy) return false;

    File file(String name) => File('$directory/$name');

    Future<Map<String, dynamic>> readJson(String name) async {
      final f = file(name);
      if (!await f.exists()) return {};
      return Map<String, dynamic>.from(
        jsonDecode(await f.readAsString()) as Map,
      );
    }

    Future<void> saveReview(Map<String, dynamic> next) async {
      final tmp = file('review.json.tmp');
      await tmp.writeAsString(jsonEncode(next), flush: true);
      await tmp.rename(file('review.json').path);
    }

    _setState(
      clipId,
      const ClipUploadState(
        phase: ClipUploadPhase.preparing,
        statusText: 'Menyiapkan berkas terenkripsi…',
      ),
    );

    try {
      final meta = metadata ?? await readJson('metadata.json');
      if (meta.isEmpty) {
        throw StateError('Metadata tugas tidak ditemukan.');
      }
      final rev = review ?? await readJson('review.json');
      var activeVersion = narrationVersion;
      var activeVoiceReview = voiceReview ?? <String, dynamic>{};
      Map<String, dynamic> activeSpecs = specs ?? {};

      if (activeVersion == null) {
        final narrationsSaved = await readJson('narrations.json');
        activeVersion = narrationsSaved['active'] as String?;
        final versions = narrationsSaved['versions'];
        if (activeVersion != null && versions is Map && versions[activeVersion] is Map) {
          final selected = Map<String, dynamic>.from(
            versions[activeVersion] as Map,
          );
          if (selected['specs'] is Map) {
            activeSpecs = Map<String, dynamic>.from(selected['specs'] as Map);
          }
          if (selected['review'] is Map) {
            activeVoiceReview = Map<String, dynamic>.from(
              selected['review'] as Map,
            );
          }
        }
      }

      if (activeSpecs.isEmpty) {
        final inspected = await _channel.invokeMapMethod<String, dynamic>(
          'inspect',
          {'id': clipId},
        );
        if (inspected == null) {
          throw StateError('Spesifikasi video MP4 tidak dapat dibaca.');
        }
        activeSpecs = Map<String, dynamic>.from(inspected);
      }

      final prepared = await _channel
          .invokeMapMethod<String, dynamic>('prepareUploadFiles', {
            'id': clipId,
          })
          .catchError((Object _) => null);
      final videoPath =
          prepared?['video_path'] as String? ?? file('video.mp4').path;
      final imuPath = prepared?['imu_path'] as String?;
      final imuFile = imuPath != null ? File(imuPath) : file('imu.csv');

      List<File> consents = consentFiles ?? [];
      if (consents.isEmpty && rev['other_people'] == true) {
        final cDir = Directory('$directory/consent');
        if (await cDir.exists()) {
          consents = await cDir
              .list()
              .where((f) => f is File && !f.path.endsWith('.part'))
              .cast<File>()
              .toList();
          consents.sort((a, b) => a.path.compareTo(b.path));
        }
      }

      final metadataJson = jsonEncode({
        for (final key in [
          'task_name',
          'category',
          'country',
          'workplace_type',
          'device',
          'recorder_role',
        ])
          key: meta[key],
        'narrated': activeVersion != null,
        'resolution': '${activeSpecs['width']}x${activeSpecs['height']}',
        'fps': activeSpecs['fps'],
        'duration': ((activeSpecs['duration_ms'] as num?) ?? 0) / 1000,
      });

      final w = activeSpecs['width'] as int? ?? 0;
      final h = activeSpecs['height'] as int? ?? 0;
      final ms = activeSpecs['duration_ms'] as int? ?? 0;
      final checks = {
        'Kontainer MP4': activeSpecs['container'] == 'video/mp4',
        'Resolusi minimal Full HD': min(w, h) >= 1080 && max(w, h) >= 1920,
        'Durasi 1–20 menit': ms >= 60000 && ms <= 1200000,
        '30 atau 60 FPS konstan': activeSpecs['cfr'] == true,
      };
      final inspectionJson = jsonEncode({...activeSpecs, 'checks': checks});

      final reviewJson = jsonEncode({
        ...rev,
        if (activeVersion != null)
          'narration': {
            'review': activeVoiceReview,
            'checks': narrationChecks(activeVoiceReview, ms),
          },
        'local_result': localResult ?? rev['local_result'] ?? 'Siap diunggah',
        'country_code': meta['country_code'],
        'region': meta['region'],
      });

      Response<dynamic> response;
      try {
        final videoUploadId = await _uploadFileInChunks(
          client,
          clipId,
          File(videoPath),
          'video',
          baseProgress: 0.0,
          progressSpan: activeVersion == null ? 0.90 : 0.75,
        );
        String? narrationUploadId;
        if (activeVersion != null) {
          narrationUploadId = await _uploadFileInChunks(
            client,
            clipId,
            file('narration/$activeVersion.mp4'),
            'narration_video',
            baseProgress: 0.75,
            progressSpan: 0.15,
          );
        }
        _setState(
          clipId,
          const ClipUploadState(
            phase: ClipUploadPhase.completing,
            progress: 0.95,
            statusText: 'Menyelesaikan arsip di server…',
          ),
        );
        response = await client.post<dynamic>(
          '/mobile/skilled-trade/clips/chunks/complete',
          data: FormData.fromMap({
            'clip_id': clipId,
            'metadata': metadataJson,
            'inspection': inspectionJson,
            'review': reviewJson,
            'video_upload_id': videoUploadId,
            if (narrationUploadId != null)
              'narration_upload_id': narrationUploadId,
            if (await imuFile.exists())
              'sensor': await MultipartFile.fromFile(imuFile.path),
            if (await file('manifest.json').exists())
              'manifest': await MultipartFile.fromFile(
                file('manifest.json').path,
              ),
            if (rev['other_people'] == true)
              'consent[]': [
                for (final f in consents) await MultipartFile.fromFile(f.path),
              ],
          }),
        );
      } on DioException catch (e) {
        final code = e.response?.statusCode;
        if (code != 404 && code != 405) rethrow;
        response = await client.post<dynamic>(
          activeVersion == null
              ? '/mobile/skilled-trade/clips'
              : '/mobile/skilled-trade/clips/narrated',
          data: FormData.fromMap({
            'clip_id': clipId,
            'metadata': metadataJson,
            'inspection': inspectionJson,
            'review': reviewJson,
            if (activeVersion != null)
              'narration_video': await MultipartFile.fromFile(
                file('narration/$activeVersion.mp4').path,
                contentType: DioMediaType('video', 'mp4'),
              ),
            'video': await MultipartFile.fromFile(
              videoPath,
              contentType: DioMediaType('video', 'mp4'),
            ),
            if (await imuFile.exists())
              'sensor': await MultipartFile.fromFile(imuFile.path),
            if (await file('manifest.json').exists())
              'manifest': await MultipartFile.fromFile(
                file('manifest.json').path,
              ),
            if (rev['other_people'] == true)
              'consent[]': [
                for (final f in consents) await MultipartFile.fromFile(f.path),
              ],
          }),
          onSendProgress: (sent, total) {
            if (total <= 0) return;
            final pct = (sent / total).clamp(0.0, 1.0);
            _setState(
              clipId,
              ClipUploadState(
                phase: ClipUploadPhase.uploading,
                progress: pct,
                statusText: 'Mengunggah ${(pct * 100).round()}%',
              ),
            );
          },
        );
      }

      if (response.data is! Map ||
          response.data['clip_id'] != clipId ||
          (activeVersion != null &&
              response.data['narration_sha256'] == null)) {
        throw StateError('Respons arsip tidak sesuai');
      }

      await saveReview({
        ...rev,
        'uploaded': true,
        'uploaded_at': DateTime.now().toUtc().toIso8601String(),
      });

      _setState(
        clipId,
        const ClipUploadState(
          phase: ClipUploadPhase.uploaded,
          progress: 1.0,
          statusText: 'Berhasil diunggah ke server',
        ),
      );
      completedRevision.value++;
      return true;
    } catch (e) {
      if (e is DioException && e.response?.statusCode == 401) {
        ApiClient.instance.clearSession();
      }
      _setState(
        clipId,
        ClipUploadState(
          phase: ClipUploadPhase.failed,
          errorMessage: formatDioError(e),
          statusText: 'Gagal mengunggah',
        ),
      );
      return false;
    } finally {
      await _channel
          .invokeMethod<void>('cleanupUploadFiles', {'id': clipId})
          .catchError((Object _) {});
    }
  }

  Future<String> _uploadFileInChunks(
    Dio client,
    String clipId,
    File source,
    String fileType, {
    required double baseProgress,
    required double progressSpan,
  }) async {
    final totalSize = await source.length();
    final totalChunks = (totalSize / chunkSizeBytes).ceil().clamp(1, 5000);
    final initRes = await client.post<dynamic>(
      '/mobile/skilled-trade/clips/chunks/init',
      data: {
        'clip_id': clipId,
        'file_type': fileType,
        'total_size': totalSize,
        'total_chunks': totalChunks,
      },
    );
    final uploadId = initRes.data is Map
        ? (initRes.data as Map)['upload_id']?.toString()
        : null;
    if (uploadId == null || uploadId.isEmpty) {
      throw StateError('Gagal memulai sesi unggah bertahap');
    }

    final raf = await source.open();
    try {
      for (var index = 0; index < totalChunks; index++) {
        final offset = index * chunkSizeBytes;
        await raf.setPosition(offset);
        final bytesToRead = min(chunkSizeBytes, totalSize - offset);
        final chunkBytes = await raf.read(bytesToRead);

        var attempt = 0;
        while (true) {
          attempt++;
          try {
            await client.post<dynamic>(
              '/mobile/skilled-trade/clips/chunks/$uploadId',
              data: FormData.fromMap({
                'index': index,
                'chunk': MultipartFile.fromBytes(
                  chunkBytes,
                  filename: 'chunk_$index.part',
                ),
              }),
              onSendProgress: (sent, total) {
                if (total <= 0) return;
                final chunkFrac = (index + (sent / total)) / totalChunks;
                final overall = (baseProgress + chunkFrac * progressSpan)
                    .clamp(0.0, 1.0);
                final uploadedMb = ((offset + sent) / (1024 * 1024))
                    .toStringAsFixed(1);
                final totalMb = (totalSize / (1024 * 1024)).toStringAsFixed(1);
                _setState(
                  clipId,
                  ClipUploadState(
                    phase: ClipUploadPhase.uploading,
                    progress: overall,
                    statusText:
                        'Mengunggah ${(overall * 100).round()}% ($uploadedMb / $totalMb MB)',
                  ),
                );
              },
            );
            break;
          } on DioException catch (e) {
            final status = e.response?.statusCode;
            if (status == 401 || status == 422 || attempt >= 3) rethrow;
            await Future<void>.delayed(Duration(seconds: attempt));
          }
        }
      }
    } finally {
      await raf.close();
    }
    return uploadId;
  }
}
