import 'dart:async';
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
    this.taskName,
    this.narrated = false,
    this.receivedAt,
    this.reason,
    this.durationSeconds = 0,
  });

  final String clipId;
  final String qcStatus; // approved | revision_requested | rejected | pending
  final String qcLabel;
  final String? taskName;
  final bool narrated;
  final DateTime? receivedAt;
  final String? reason;
  final double durationSeconds;
}

class ServerClipsSnapshot {
  const ServerClipsSnapshot({
    this.byId = const {},
    this.approvedSeconds = 0,
    this.uploadedSeconds = 0,
    this.rejectedSeconds = 0,
    this.fetchedFromServer = false,
  });

  final Map<String, ServerClipStatus> byId;
  final double approvedSeconds;
  final double uploadedSeconds;
  final double rejectedSeconds;
  final bool fetchedFromServer;
}

class AccountClipHistory {
  static String? normalizeOwnerId(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return s.isEmpty ? null : s;
  }

  static String? normalizeEmail(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim().toLowerCase();
    return s.isEmpty ? null : s;
  }

  /// Returns true if a local clip belongs to [currentUser].
  ///
  /// - If the clip carries `owner_user_id` or `owner_email`, it MUST match the
  ///   logged-in user.
  /// - For legacy local clips (recorded before owner tagging):
  ///   - If the clip is on [serverSnapshot] for this user, it belongs to them.
  ///   - If the clip was already uploaded (`uploaded == true`) and the server
  ///     snapshot was successfully fetched yet does NOT contain it, it belongs
  ///     to another account and is hidden.
  static bool belongsToCurrentUser(
    Map<dynamic, dynamic> clip, {
    required Map<String, dynamic>? currentUser,
    required ServerClipsSnapshot serverSnapshot,
  }) {
    final currentId = normalizeOwnerId(currentUser?['id']);
    final currentEmail = normalizeEmail(currentUser?['email']);

    final clipOwnerId = normalizeOwnerId(clip['owner_user_id']);
    final clipOwnerEmail = normalizeEmail(clip['owner_email']);

    if (clipOwnerId != null || clipOwnerEmail != null) {
      if (currentId == null && currentEmail == null) return false;
      if (clipOwnerId != null && currentId != null) {
        return clipOwnerId == currentId;
      }
      if (clipOwnerEmail != null && currentEmail != null) {
        return clipOwnerEmail == currentEmail;
      }
      return false;
    }

    // Legacy clip without owner_user_id/owner_email in metadata.json
    final id = (clip['id'] ?? '').toString().toLowerCase();
    if (id.isNotEmpty && serverSnapshot.byId.containsKey(id)) {
      return true;
    }
    // When logged in, never leak untagged legacy clips from previous accounts
    // unless the server confirms ownership for this user.
    if (currentId != null || currentEmail != null) {
      return false;
    }
    return true;
  }

  static List<Map<String, dynamic>> filterLocalClips(
    List<dynamic> localClips, {
    required Map<String, dynamic>? currentUser,
    required ServerClipsSnapshot serverSnapshot,
  }) {
    final out = <Map<String, dynamic>>[];
    for (final raw in localClips) {
      if (raw is! Map) continue;
      if (!belongsToCurrentUser(
        raw,
        currentUser: currentUser,
        serverSnapshot: serverSnapshot,
      )) {
        continue;
      }
      out.add(Map<String, dynamic>.from(raw));
    }
    return out;
  }

  /// Filters local clips by active account and merges in cloud-only clips
  /// recorded on other devices from [serverSnapshot], sorted newest-first.
  static List<Map<String, dynamic>> mergeLocalAndServer({
    required List<dynamic> localClips,
    required ServerClipsSnapshot serverSnapshot,
    required Map<String, dynamic>? currentUser,
  }) {
    final merged = <Map<String, dynamic>>[];
    final seenIds = <String>{};

    for (final clip in filterLocalClips(
      localClips,
      currentUser: currentUser,
      serverSnapshot: serverSnapshot,
    )) {
      final id = (clip['id'] ?? '').toString().toLowerCase();
      if (id.isNotEmpty) seenIds.add(id);
      merged.add({
        ...clip,
        'is_local': true,
      });
    }

    for (final entry in serverSnapshot.byId.entries) {
      final id = entry.key.toLowerCase();
      if (seenIds.contains(id)) continue;
      final sc = entry.value;
      merged.add({
        'id': sc.clipId,
        'time': (sc.receivedAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .millisecondsSinceEpoch,
        'directory': null,
        'task': (sc.taskName != null && sc.taskName!.trim().isNotEmpty)
            ? sc.taskName!.trim()
            : 'Rekaman',
        'duration_ms': (sc.durationSeconds * 1000).round(),
        'uploaded': true,
        'is_local': false,
        'narrated': sc.narrated,
      });
    }

    merged.sort(
      (a, b) => ((b['time'] as num?)?.toInt() ?? 0).compareTo(
        (a['time'] as num?)?.toInt() ?? 0,
      ),
    );
    return merged;
  }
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
          final rawDate = item['received_at']?.toString();
          map[id] = ServerClipStatus(
            clipId: id,
            taskName: item['task_name']?.toString(),
            narrated: item['narrated'] == true,
            receivedAt: rawDate != null ? DateTime.tryParse(rawDate)?.toLocal() : null,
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
        fetchedFromServer: true,
      );
    } catch (_) {
      return const ServerClipsSnapshot();
    }
  }
}

class UploadQueueManager {
  UploadQueueManager._() {
    _lastToken = ApiClient.instance.token;
    ApiClient.instance.tokenNotifier.addListener(_onAuthTokenChanged);
  }

  static final UploadQueueManager instance = UploadQueueManager._();

  String? _lastToken;

  void _onAuthTokenChanged() {
    final next = ApiClient.instance.token;
    if (next != _lastToken) {
      _lastToken = next;
      clearStates();
    }
  }

  static const MethodChannel _channel = MethodChannel(
    'kamerakita.ai/camera_sensor',
  );
  static const int chunkSizeBytes = 5 * 1024 * 1024; // 5 MB default
  static const int parallelWorkers = 4;

  static (int chunkSize, int workers) adaptiveProfile(int totalBytes) {
    const mb = 1024 * 1024;
    if (totalBytes >= 500 * mb) {
      return (12 * mb, 6); // 1GB+ -> 12 MB x 6 workers
    }
    if (totalBytes >= 100 * mb) {
      return (8 * mb, 5); // 100-500 MB -> 8 MB x 5 workers
    }
    return (5 * mb, 4); // < 100 MB -> 5 MB x 4 workers
  }

  final ValueNotifier<Map<String, ClipUploadState>> statesNotifier =
      ValueNotifier<Map<String, ClipUploadState>>({});

  final ValueNotifier<int> completedRevision = ValueNotifier<int>(0);
  final Map<String, CancelToken> _activeCancelTokens = {};

  void cancelUpload(String clipId) {
    final token = _activeCancelTokens[clipId];
    if (token != null && !token.isCancelled) {
      token.cancel('Dibatalkan oleh pengguna');
    }
  }

  void clearStates() {
    for (final token in _activeCancelTokens.values) {
      if (!token.isCancelled) {
        token.cancel('Sesi akun berubah');
      }
    }
    _activeCancelTokens.clear();
    statesNotifier.value = {};
  }

  ClipUploadState stateFor(String clipId) =>
      statesNotifier.value[clipId] ?? const ClipUploadState();

  void _setState(String clipId, ClipUploadState next) {
    statesNotifier.value = {...statesNotifier.value, clipId: next};
  }

  static String formatDioError(Object error) {
    if (error is DioException) {
      if (error.type == DioExceptionType.cancel) {
        return 'Unggahan dibatalkan. Tekan Coba Lagi untuk melanjutkan dari checkpoint.';
      }
      final status = error.response?.statusCode;
      final data = error.response?.data;
      if (status == 401) {
        return 'Sesi login berakhir (401). Silakan masuk kembali.';
      }
      if (status == 413) {
        return 'Ukuran berkas melebihi batas server (413).';
      }
      if (status == 403 || status == 400) {
        if (data is String && data.contains('<Message>')) {
          final match = RegExp(r'<Message>(.*?)</Message>').firstMatch(data);
          if (match != null) {
            return 'Penyimpanan R2 menolak ($status): ${match.group(1)}';
          }
        }
        return 'Akses unggah ditolak ($status). Tekan Coba Lagi untuk sesi baru.';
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

    final cancelToken = CancelToken();
    _activeCancelTokens[clipId] = cancelToken;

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
      final frameTsPath = prepared?['frame_timestamps_path'] as String?;
      final frameTsFile = frameTsPath != null
          ? File(frameTsPath)
          : file('frame_timestamps.csv');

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

      final manifestMap = await readJson('manifest.json');
      final integrityMap = manifestMap['integrity'] is Map
          ? Map<String, dynamic>.from(manifestMap['integrity'] as Map)
          : const <String, dynamic>{};
      final videoSha256 = await _resolveFileSha256(
        File(videoPath),
        preferredSha256: integrityMap['video_sha256']?.toString(),
      );
      final narrationFile = activeVersion != null
          ? file('narration/$activeVersion.mp4')
          : null;
      final narrationSha256 = narrationFile != null && await narrationFile.exists()
          ? await _resolveFileSha256(narrationFile)
          : null;

      Response<dynamic> response;
      try {
        final videoResult = await _uploadFileParallelV2(
          client,
          clipId,
          File(videoPath),
          'video',
          expectedSha256: videoSha256,
          checkpointFile: file('upload_checkpoint_video.json'),
          cancelToken: cancelToken,
          baseProgress: 0.0,
          progressSpan: activeVersion == null ? 0.90 : 0.75,
        );
        _ParallelUploadResult? narrationResult;
        if (activeVersion != null) {
          narrationResult = await _uploadFileParallelV2(
            client,
            clipId,
            file('narration/$activeVersion.mp4'),
            'narration_video',
            expectedSha256: narrationSha256,
            checkpointFile: file('upload_checkpoint_narration.json'),
            cancelToken: cancelToken,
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
          '/mobile/uploads/${videoResult.sessionId}/complete',
          cancelToken: cancelToken,
          data: FormData.fromMap({
            'clip_id': clipId,
            'metadata': metadataJson,
            'inspection': inspectionJson,
            'review': reviewJson,
            if (videoSha256 != null) 'video_sha256': videoSha256,
            if (videoResult.parts.isNotEmpty)
              'parts': jsonEncode(videoResult.parts),
            if (narrationResult != null) ...{
              'narration_session_id': narrationResult.sessionId,
              if (narrationSha256 != null) 'narration_sha256': narrationSha256,
              if (narrationResult.parts.isNotEmpty)
                'narration_parts': jsonEncode(narrationResult.parts),
            },
            if (await imuFile.exists())
              'sensor': await MultipartFile.fromFile(imuFile.path),
            if (await frameTsFile.exists())
              'frame_timestamps': await MultipartFile.fromFile(frameTsFile.path),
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
        } on DioException catch (legacyErr) {
          final legacyCode = legacyErr.response?.statusCode;
          if (legacyCode != 404 && legacyCode != 405) rethrow;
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
      for (final cp in [
        file('upload_checkpoint_video.json'),
        file('upload_checkpoint_narration.json'),
      ]) {
        if (await cp.exists()) await cp.delete();
      }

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
      _activeCancelTokens.remove(clipId);
      await _channel
          .invokeMethod<void>('cleanupUploadFiles', {'id': clipId})
          .catchError((Object _) {});
    }
  }

  static Stream<Uint8List> _sliceBytes(
    Uint8List bytes, [
    int sliceSize = 65536,
  ]) async* {
    for (var offset = 0; offset < bytes.length; offset += sliceSize) {
      final end = min(offset + sliceSize, bytes.length);
      yield Uint8List.sublistView(bytes, offset, end);
    }
  }

  static final RegExp _sha256HexRe = RegExp(r'^[a-fA-F0-9]{64}$');

  Future<String?> _resolveFileSha256(
    File source, {
    String? preferredSha256,
  }) async {
    final trimmed = preferredSha256?.trim().toLowerCase();
    if (trimmed != null && _sha256HexRe.hasMatch(trimmed)) {
      return trimmed;
    }
    try {
      final nativeHash = await _channel.invokeMethod<String>('sha256File', {
        'path': source.path,
      });
      final clean = nativeHash?.trim().toLowerCase();
      if (clean != null && _sha256HexRe.hasMatch(clean)) {
        return clean;
      }
    } catch (_) {
      // Ignore in widget tests without native handler.
    }
    return null;
  }

  Future<_ParallelUploadResult> _uploadFileParallelV2(
    Dio client,
    String clipId,
    File source,
    String assetType, {
    String? expectedSha256,
    required File checkpointFile,
    required CancelToken cancelToken,
    required double baseProgress,
    required double progressSpan,
  }) async {
    final totalBytes = await source.length();
    final (chosenChunkSize, workersCount) = adaptiveProfile(totalBytes);

    String? sessionId;
    String? driver;
    int effectiveChunkSize = chosenChunkSize;
    int totalParts = (totalBytes / effectiveChunkSize).ceil().clamp(1, 10000);
    Map<int, String> presignedList = const {};
    final etagByPart = <int, String>{};
    final completedPartSet = <int>{};

    if (await checkpointFile.exists()) {
      try {
        final saved = jsonDecode(await checkpointFile.readAsString());
        if (saved is Map &&
            saved['total_bytes'] == totalBytes &&
            saved['chunk_size'] == chosenChunkSize &&
            saved['session_id'] is String &&
            saved['driver'] is String) {
          final createdMs = (saved['created_at_ms'] as num?)?.toInt() ?? 0;
          final ageMs = DateTime.now().millisecondsSinceEpoch - createdMs;
          // Reuse checkpoint if under 90 minutes old (well inside 2h R2 TTL).
          if (ageMs < 90 * 60 * 1000) {
            sessionId = saved['session_id'] as String;
            driver = saved['driver'] as String;
            if (saved['presigned_parts'] is Map) {
              presignedList = (saved['presigned_parts'] as Map).map(
                (k, v) => MapEntry(int.parse(k.toString()), v.toString()),
              );
            }
            if (saved['etags'] is Map) {
              for (final entry in (saved['etags'] as Map).entries) {
                final p = int.parse(entry.key.toString());
                etagByPart[p] = entry.value.toString();
                completedPartSet.add(p);
              }
            }
            if (saved['completed_parts'] is List) {
              for (final p in (saved['completed_parts'] as List)) {
                completedPartSet.add((p as num).toInt());
              }
            }
          }
        }
      } catch (_) {}
    }

    if (sessionId == null || driver == null) {
      final initRes = await client.post<dynamic>(
        '/mobile/uploads/init',
        cancelToken: cancelToken,
        data: {
          'clip_id': clipId,
          'asset_type': assetType,
          'total_bytes': totalBytes,
          'chunk_size': chosenChunkSize,
          if (expectedSha256 != null) 'sha256': expectedSha256,
        },
      );
      final initData = initRes.data as Map;
      sessionId = initData['upload_session_id'].toString();
      driver = initData['driver'].toString();
      effectiveChunkSize =
          (initData['chunk_size'] as num?)?.toInt() ?? chosenChunkSize;
      totalParts = (initData['total_parts'] as num?)?.toInt() ??
          (totalBytes / effectiveChunkSize).ceil().clamp(1, 10000);
      presignedList = initData['parts'] is List
          ? Map<int, String>.fromEntries(
              (initData['parts'] as List).whereType<Map>().map(
                (p) => MapEntry(
                  (p['part_number'] as num).toInt(),
                  p['url'].toString(),
                ),
              ),
            )
          : const <int, String>{};
    }

    final sentByPart = List<int>.filled(totalParts, 0);
    for (final p in completedPartSet) {
      if (p >= 1 && p <= totalParts) {
        final offset = (p - 1) * effectiveChunkSize;
        sentByPart[p - 1] = min(effectiveChunkSize, totalBytes - offset);
      }
    }

    var checkpointWriteChain = Future<void>.value();
    Future<void> saveCheckpoint() {
      checkpointWriteChain = checkpointWriteChain.then((_) async {
        try {
          final tmp = File('${checkpointFile.path}.tmp');
          await tmp.writeAsString(
            jsonEncode({
              'session_id': sessionId,
              'driver': driver,
              'total_bytes': totalBytes,
              'chunk_size': effectiveChunkSize,
              'created_at_ms': DateTime.now().millisecondsSinceEpoch,
              'presigned_parts': {
                for (final e in presignedList.entries) e.key.toString(): e.value,
              },
              'etags': {
                for (final e in etagByPart.entries) e.key.toString(): e.value,
              },
              'completed_parts': completedPartSet.toList(),
            }),
            flush: true,
          );
          await tmp.rename(checkpointFile.path);
        } catch (_) {}
      });
      return checkpointWriteChain;
    }

    await saveCheckpoint();

    final r2Dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(minutes: 3),
        receiveTimeout: const Duration(minutes: 1),
      ),
    );

    final initialSent = sentByPart.fold<int>(0, (a, b) => a + b);
    final startedAtMs = DateTime.now().millisecondsSinceEpoch;

    void emitProgress() {
      final totalSent = sentByPart.fold<int>(0, (a, b) => a + b);
      final frac = totalBytes > 0 ? (totalSent / totalBytes).clamp(0.0, 1.0) : 1.0;
      final overall = (baseProgress + frac * progressSpan).clamp(0.0, 1.0);
      final sentMb = (totalSent / (1024 * 1024)).toStringAsFixed(1);
      final totalMb = (totalBytes / (1024 * 1024)).toStringAsFixed(1);
      final elapsedSec =
          (DateTime.now().millisecondsSinceEpoch - startedAtMs) / 1000.0;
      final deltaBytes = max(0, totalSent - initialSent);
      final speedMb =
          elapsedSec >= 1.0 ? (deltaBytes / (1024 * 1024)) / elapsedSec : 0.0;
      final speedSuffix =
          speedMb >= 0.05 ? ' · ${speedMb.toStringAsFixed(1)} MB/s' : '';
      _setState(
        clipId,
        ClipUploadState(
          phase: ClipUploadPhase.uploading,
          progress: overall,
          statusText:
              'Mengunggah ${(overall * 100).round()}% ($sentMb / $totalMb MB$speedSuffix)',
        ),
      );
    }

    emitProgress();

    var nextPart = 1;
    Future<void> worker() async {
      final workerRaf = await source.open();
      try {
        while (true) {
          if (cancelToken.isCancelled) {
            throw DioException.requestCancelled(
              requestOptions: RequestOptions(path: '/mobile/uploads'),
              reason: cancelToken.cancelError?.error,
            );
          }
          final partNumber = nextPart;
          if (partNumber > totalParts) return;
          nextPart++;
          if (completedPartSet.contains(partNumber)) continue;

          final offset = (partNumber - 1) * effectiveChunkSize;
          final bytesToRead = min(effectiveChunkSize, totalBytes - offset);
          await workerRaf.setPosition(offset);
          final chunkBytes = await workerRaf.read(bytesToRead);

          var attempt = 0;
          while (true) {
            attempt++;
            final partToken = CancelToken();
            cancelToken.whenCancel.then((err) {
              if (!partToken.isCancelled) {
                partToken.cancel(err.error);
              }
            });
            var lastProgressMs = DateTime.now().millisecondsSinceEpoch;
            var stalled = false;
            final watchdog = Timer.periodic(const Duration(seconds: 5), (t) {
              if (DateTime.now().millisecondsSinceEpoch - lastProgressMs >
                  35000) {
                stalled = true;
                if (!partToken.isCancelled) {
                  partToken.cancel('Part $partNumber stalled');
                }
                t.cancel();
              }
            });

            try {
              if (driver == 'r2_multipart') {
                final url = presignedList[partNumber];
                if (url == null || url.isEmpty) {
                  throw StateError('Presigned URL part $partNumber tidak tersedia.');
                }
                final putRes = await r2Dio.put<dynamic>(
                  url,
                  cancelToken: partToken,
                  data: _sliceBytes(chunkBytes),
                  options: Options(
                    headers: {
                      'Content-Length': chunkBytes.length,
                      'Content-Type': 'video/mp4',
                    },
                  ),
                  onSendProgress: (sent, _) {
                    lastProgressMs = DateTime.now().millisecondsSinceEpoch;
                    sentByPart[partNumber - 1] = sent.clamp(
                      0,
                      chunkBytes.length,
                    );
                    emitProgress();
                  },
                );
                final etag = putRes.headers.value('etag') ??
                    putRes.headers.value('ETag') ??
                    '';
                if (etag.isEmpty) {
                  throw StateError('R2 tidak mengembalikan ETag untuk part $partNumber.');
                }
                etagByPart[partNumber] = etag;
              } else {
                await client.post<dynamic>(
                  '/mobile/uploads/$sessionId/part',
                  cancelToken: partToken,
                  data: FormData.fromMap({
                    'part_number': partNumber,
                    'chunk': MultipartFile.fromBytes(
                      chunkBytes,
                      filename: 'part_$partNumber.part',
                    ),
                  }),
                  onSendProgress: (sent, total) {
                    lastProgressMs = DateTime.now().millisecondsSinceEpoch;
                    if (total <= 0) return;
                    final scaled = ((sent / total) * chunkBytes.length).round();
                    sentByPart[partNumber - 1] = scaled.clamp(
                      0,
                      chunkBytes.length,
                    );
                    emitProgress();
                  },
                );
              }
              sentByPart[partNumber - 1] = chunkBytes.length;
              completedPartSet.add(partNumber);
              emitProgress();
              await saveCheckpoint();
              break;
            } on DioException catch (e) {
              if (cancelToken.isCancelled) rethrow;
              final status = e.response?.statusCode;
              if (status == 400 || status == 403 || status == 404) {
                if (await checkpointFile.exists()) {
                  await checkpointFile.delete().catchError((Object _) => checkpointFile);
                }
                rethrow;
              }
              if (status == 401 || status == 422 || attempt >= 3) {
                if (stalled) {
                  throw DioException.sendTimeout(
                    timeout: const Duration(seconds: 35),
                    requestOptions: e.requestOptions,
                  );
                }
                rethrow;
              }
              sentByPart[partNumber - 1] = 0;
              emitProgress();
              await Future<void>.delayed(Duration(seconds: attempt));
            } finally {
              watchdog.cancel();
            }
          }
        }
      } finally {
        await workerRaf.close();
      }
    }

    await Future.wait([
      for (var i = 0; i < min(workersCount, totalParts); i++) worker(),
    ]);

    final completedParts = driver == 'r2_multipart'
        ? [
            for (var p = 1; p <= totalParts; p++)
              {'part': p, 'etag': etagByPart[p] ?? ''},
          ]
        : const <Map<String, dynamic>>[];

    return _ParallelUploadResult(sessionId: sessionId, parts: completedParts);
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

class _ParallelUploadResult {
  const _ParallelUploadResult({required this.sessionId, required this.parts});

  final String sessionId;
  final List<Map<String, dynamic>> parts;
}
