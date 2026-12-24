import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api_client.dart';
import 'clip_review.dart';
import 'capture_theme.dart';
import 'upload_queue.dart';

class RecordTab extends StatefulWidget {
  const RecordTab({super.key, required this.task});

  final Map<String, dynamic> task;

  @override
  State<RecordTab> createState() => _RecordTabState();
}

const _camera = MethodChannel('kamerakita.ai/camera_sensor');
final historyRevision = ValueNotifier<int>(0);

class RecordingHistory extends StatelessWidget {
  const RecordingHistory({super.key, this.highlightId});

  final String? highlightId;

  static String _formatDuration(int? ms) {
    if (ms == null || ms <= 0) return '';
    final totalSec = ms ~/ 1000;
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    return '$mins:${secs.toString().padLeft(2, '0')}';
  }

  Future<void> _uploadClip(BuildContext context, Map clip) async {
    final id = clip['id'] as String?;
    final dir = clip['directory'] as String?;
    if (id == null || dir == null) return;
    final client = await ArchiveSession.connect(context);
    if (client == null) return;
    final ok = await UploadQueueManager.instance.uploadClip(
      clipId: id,
      directory: dir,
      client: client,
    );
    if (ok) historyRevision.value++;
  }

  void _showServerClipDetails(
    BuildContext context,
    Map<String, dynamic> clip,
    ServerClipStatus? serverClip,
  ) {
    final taskName = clip['task'] as String? ?? 'Rekaman';
    final id = clip['id'] as String? ?? '';
    final timeMs = (clip['time'] as num?)?.toInt() ?? 0;
    final date = timeMs > 0 ? DateTime.fromMillisecondsSinceEpoch(timeMs) : null;
    final durationStr = _formatDuration((clip['duration_ms'] as num?)?.toInt());
    final qcLabel = serverClip?.qcLabel ?? 'Menunggu review';
    final reason = serverClip?.reason;

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(taskName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Rekaman ini tersimpan di server (diunggah dari perangkat lain atau sesi sebelumnya). Berkas video lokal tidak tersimpan di perangkat ini.',
              style: TextStyle(fontSize: 13, color: brandMuted),
            ),
            const SizedBox(height: 12),
            if (date != null)
              Text(
                'Waktu unggah: ${MaterialLocalizations.of(context).formatShortDate(date)} · ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                style: const TextStyle(fontSize: 13),
              ),
            if (durationStr.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Durasi: $durationStr',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Status QC: $qcLabel',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (reason != null && reason.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Catatan: $reason',
                  style: const TextStyle(fontSize: 13, color: Color(0xFFB91C1C)),
                ),
              ),
            if (id.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'ID Klip: $id',
                  style: const TextStyle(fontSize: 11.5, color: brandMuted),
                ),
              ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const KameraKitaBrandTitle(section: 'Rekaman Saya')),
      body: ValueListenableBuilder<Map<String, dynamic>?>(
        valueListenable: ApiClient.instance.userNotifier,
        builder: (context, currentUser, _) => ValueListenableBuilder<int>(
          valueListenable: historyRevision,
          builder: (context, revision, _) => FutureBuilder<(List<dynamic>?, ServerClipsSnapshot)>(
            future: () async {
              final localFuture = kIsWeb
                  ? Future.value(<dynamic>[
                      {
                        'id': 'preview-clip-1',
                        'time': DateTime.now()
                            .subtract(const Duration(hours: 2))
                            .millisecondsSinceEpoch,
                        'directory': '/preview/1',
                        'task': 'Woodworking',
                        'duration_ms': 360000,
                        'uploaded': false,
                      },
                      {
                        'id': 'preview-clip-2',
                        'time': DateTime.now()
                            .subtract(const Duration(days: 1))
                            .millisecondsSinceEpoch,
                        'directory': '/preview/2',
                        'task': 'Soldering and microsoldering',
                        'duration_ms': 480000,
                        'uploaded': true,
                      },
                    ])
                  : _camera
                        .invokeListMethod<dynamic>('history')
                        .catchError((Object _) => <dynamic>[]);
              final results = await Future.wait<dynamic>([
                localFuture,
                ServerClipStatusRepository.fetch(),
              ]);
              return (
                results[0] as List<dynamic>?,
                results[1] as ServerClipsSnapshot,
              );
            }(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(child: Text('Gagal membaca riwayat.'));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final localClips = snapshot.data!.$1 ?? const <dynamic>[];
              final serverSnapshot = snapshot.data!.$2;
              final clips = AccountClipHistory.mergeLocalAndServer(
                localClips: localClips,
                serverSnapshot: serverSnapshot,
                currentUser: currentUser,
              );
              if (clips.isEmpty) {
                return RefreshIndicator(
                  onRefresh: () async {
                    historyRevision.value++;
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: const [
                      SizedBox(height: 160),
                      Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.video_library_outlined,
                                size: 44,
                                color: brandBlue,
                              ),
                              SizedBox(height: 14),
                              Text(
                                'Belum ada rekaman tersimpan.',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Mulai dari tab Beranda untuk menyiapkan rekaman.',
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }
              return ValueListenableBuilder<Map<String, ClipUploadState>>(
                valueListenable: UploadQueueManager.instance.statesNotifier,
                builder: (context, uploadStates, _) {
                  return RefreshIndicator(
                    onRefresh: () async {
                      historyRevision.value++;
                    },
                    child: ListView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
                      itemCount: clips.length,
                      itemBuilder: (context, index) {
                        final clip = clips[index];
                        final id = clip['id'] as String? ?? '';
                        final isLocal = clip['is_local'] != false;
                        final timeMs = (clip['time'] as num?)?.toInt() ?? 0;
                        final date = timeMs > 0
                            ? DateTime.fromMillisecondsSinceEpoch(timeMs)
                            : null;
                        final durationStr = _formatDuration(
                          (clip['duration_ms'] as num?)?.toInt(),
                        );
                        final up = uploadStates[id] ?? const ClipUploadState();
                        final serverClip =
                            serverSnapshot.byId[id.toLowerCase()];
                        final isUploaded =
                            clip['uploaded'] == true ||
                            up.phase == ClipUploadPhase.uploaded ||
                            serverClip != null;
                        final isNew = highlightId != null && highlightId == id;

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                            side: BorderSide(
                              color: isNew
                                  ? brandBlue.withValues(alpha: 0.65)
                                  : brandLine.withValues(alpha: 0.8),
                              width: isNew ? 1.5 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: isUploaded
                                      ? const Color(0xFFDCFCE7)
                                      : brandSky,
                                  foregroundColor: isUploaded
                                      ? const Color(0xFF15803D)
                                      : brandBlue,
                                  child: Icon(
                                    isUploaded
                                        ? Icons.cloud_done_rounded
                                        : Icons.play_arrow_rounded,
                                  ),
                                ),
                                title: Text(
                                  clip['task'] as String? ?? 'Rekaman',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  [
                                    if (date != null)
                                      '${MaterialLocalizations.of(context).formatShortDate(date)} · ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                                    if (durationStr.isNotEmpty) durationStr,
                                    if (!isLocal) 'Perangkat lain',
                                  ].join(' · '),
                                ),
                                trailing: IconButton(
                                  tooltip: isLocal
                                      ? 'Detail dan QC'
                                      : 'Info arsip server',
                                  icon: Icon(
                                    isLocal
                                        ? Icons.fact_check_outlined
                                        : Icons.info_outline_rounded,
                                  ),
                                  onPressed: () async {
                                    if (!isLocal) {
                                      _showServerClipDetails(
                                        context,
                                        clip,
                                        serverClip,
                                      );
                                      return;
                                    }
                                    await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => ClipReview(
                                          id: id,
                                          directory: clip['directory'],
                                        ),
                                      ),
                                    );
                                    historyRevision.value++;
                                  },
                                ),
                                onTap: () async {
                                  if (!isLocal) {
                                    _showServerClipDetails(
                                      context,
                                      clip,
                                      serverClip,
                                    );
                                    return;
                                  }
                                  try {
                                    await _camera.invokeMethod('play', {'id': id});
                                  } on PlatformException catch (e) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            e.message ?? 'Gagal memutar rekaman',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    if (up.isBusy) ...[
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(999),
                                        child: LinearProgressIndicator(
                                          value: up.progress,
                                          minHeight: 7,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              up.statusText ?? 'Mengunggah…',
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: brandBlue,
                                              ),
                                            ),
                                          ),
                                          TextButton(
                                            style: TextButton.styleFrom(
                                              visualDensity: VisualDensity.compact,
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize.shrinkWrap,
                                              foregroundColor:
                                                  const Color(0xFFB91C1C),
                                            ),
                                            onPressed: () => UploadQueueManager
                                                .instance
                                                .cancelUpload(id),
                                            child: const Text('Batalkan'),
                                          ),
                                        ],
                                      ),
                                    ] else if (up.phase ==
                                        ClipUploadPhase.failed) ...[
                                      Container(
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF2F2),
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: const Color(0xFFFECACA),
                                          ),
                                        ),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Icon(
                                              Icons.error_outline_rounded,
                                              size: 18,
                                              color: Color(0xFFB91C1C),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                up.errorMessage ??
                                                    'Gagal mengunggah rekaman.',
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  color: Color(0xFFB91C1C),
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: [
                                          if (isLocal)
                                            TextButton(
                                              onPressed: () async {
                                                await Navigator.push(
                                                  context,
                                                  MaterialPageRoute(
                                                    builder: (_) => ClipReview(
                                                      id: id,
                                                      directory: clip['directory'],
                                                    ),
                                                  ),
                                                );
                                                historyRevision.value++;
                                              },
                                              child: const Text('Detail & QC'),
                                            ),
                                          const SizedBox(width: 8),
                                          FilledButton.icon(
                                            onPressed: () =>
                                                _uploadClip(context, clip),
                                            icon: const Icon(
                                              Icons.refresh_rounded,
                                              size: 18,
                                            ),
                                            label: const Text('Coba Lagi'),
                                          ),
                                        ],
                                      ),
                                    ] else if (isUploaded) ...[
                                      Builder(
                                        builder: (context) {
                                          final qcStatus =
                                              serverClip?.qcStatus ?? 'pending';
                                          final (icon, color, label) =
                                              switch (qcStatus) {
                                            'approved' => (
                                              Icons.verified_rounded,
                                              const Color(0xFF15803D),
                                              'Lulus · Disetujui server',
                                            ),
                                            'revision_requested' => (
                                              Icons.edit_note_rounded,
                                              const Color(0xFFD97706),
                                              'Perlu revisi${serverClip?.reason != null && serverClip!.reason!.isNotEmpty ? ': ${serverClip.reason}' : ''}',
                                            ),
                                            'rejected' => (
                                              Icons.cancel_rounded,
                                              const Color(0xFFB91C1C),
                                              'Ditolak${serverClip?.reason != null && serverClip!.reason!.isNotEmpty ? ': ${serverClip.reason}' : ''}',
                                            ),
                                            _ => (
                                              Icons.hourglass_top_rounded,
                                              brandBlue,
                                              'Tersimpan di server · Menunggu review',
                                            ),
                                          };
                                          return Row(
                                            children: [
                                              Icon(icon, size: 16, color: color),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  label,
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: color,
                                                  ),
                                                ),
                                              ),
                                              TextButton(
                                                onPressed: () async {
                                                  if (!isLocal) {
                                                    _showServerClipDetails(
                                                      context,
                                                      clip,
                                                      serverClip,
                                                    );
                                                    return;
                                                  }
                                                  await Navigator.push(
                                                    context,
                                                    MaterialPageRoute(
                                                      builder: (_) => ClipReview(
                                                        id: id,
                                                        directory:
                                                            clip['directory'],
                                                      ),
                                                    ),
                                                  );
                                                  historyRevision.value++;
                                                },
                                                child: const Text('Detail'),
                                              ),
                                            ],
                                          );
                                        },
                                      ),
                                    ] else ...[
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              isNew
                                                  ? 'Rekaman tersimpan · Siap diunggah'
                                                  : 'Belum diunggah ke server',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: isNew
                                                    ? brandBlue
                                                    : brandMuted,
                                              ),
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () async {
                                              await Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (_) => ClipReview(
                                                    id: id,
                                                    directory: clip['directory'],
                                                  ),
                                                ),
                                              );
                                              historyRevision.value++;
                                            },
                                            child: const Text('Detail & QC'),
                                          ),
                                          const SizedBox(width: 6),
                                          FilledButton.icon(
                                            onPressed: () =>
                                                _uploadClip(context, clip),
                                            icon: const Icon(
                                              Icons.cloud_upload_rounded,
                                              size: 18,
                                            ),
                                            label: const Text('Unggah'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class RecordingButton extends StatelessWidget {
  const RecordingButton({
    super.key,
    required this.recording,
    required this.landscape,
    required this.ready,
    required this.busy,
    required this.onPressed,
  });

  final bool recording, landscape, ready, busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      minimumSize: const Size(116, 52),
      backgroundColor: recording ? const Color(0xFFB91C1C) : null,
    ),
    onPressed: !busy && (recording || (ready && landscape)) ? onPressed : null,
    icon: Icon(recording ? Icons.stop : Icons.fiber_manual_record),
    label: Text(recording ? 'Stop' : 'Rekam'),
  );
}

class _RecordTabState extends State<RecordTab> {
  static const orientation = EventChannel('kamerakita.ai/orientation');
  static const perception = EventChannel('kamerakita.ai/perception');
  StreamSubscription<dynamic>? subscription;
  StreamSubscription<dynamic>? _perceptionSub;
  Timer? _handDebounce;
  Map<String, dynamic> imu = {};
  Timer? monitor;
  bool polling = false;
  bool get sensorsReady =>
      imu['accelerometer'] == true && imu['gyroscope'] == true;

  bool handTrackingAvailable = false;
  int? _stableHandCount;

  Future<void> refreshImu() async {
    if (polling) return;
    polling = true;
    try {
      final value = await _camera.invokeMapMethod<String, dynamic>('imuStatus');
      if (mounted) setState(() => imu = value ?? {});
    } on PlatformException {
      if (mounted) setState(() => imu = {});
    } finally {
      polling = false;
    }
  }

  bool landscape = false;
  bool ready = false;
  bool recording = false;
  bool busy = false;
  int countdown = 0;
  int _recordingSeconds = 0;
  Timer? _recordingTicker;
  String? cameraError;

  bool hasWide = false;
  bool isWide = false;
  String wideLabel = '0.5x';
  String wideMode = 'none';
  double currentZoom = 1.0;

  void _applyCameraCapabilities(Map<String, dynamic>? caps) {
    if (caps == null) return;
    hasWide = caps['has_wide'] == true;
    isWide = caps['is_wide'] == true;
    wideLabel = (caps['wide_label'] as String?) ?? '0.5x';
    wideMode = (caps['wide_mode'] as String?) ?? 'none';
    currentZoom = (caps['current_zoom'] as num?)?.toDouble() ?? 1.0;
    handTrackingAvailable = caps['hand_tracking_available'] == true;
  }

  Future<void> _switchLens(bool wide) async {
    if (busy || (recording && wideMode == 'physical')) return;
    setState(() => busy = true);
    try {
      final caps = await _camera.invokeMapMethod<String, dynamic>(
        'switchLens',
        {'wide': wide},
      );
      if (mounted) {
        setState(() => _applyCameraCapabilities(caps));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengganti lensa: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void initState() {
    super.initState();
    subscription = orientation.receiveBroadcastStream().listen(
      (state) {
        if (mounted) {
          setState(
            () => landscape =
                state == 'LANDSCAPE_LEFT' || state == 'LANDSCAPE_RIGHT',
          );
        }
      },
      onError: (Object e) {
        if (mounted) setState(() => cameraError = e.toString());
      },
    );
    _perceptionSub = perception.receiveBroadcastStream().listen(
      _onPerceptionEvent,
      onError: (Object _) {},
    );
  }

  void _onPerceptionEvent(dynamic event) {
    if (!mounted || event is! Map) return;
    if (event['event'] == 'recording_error') {
      _recordingTicker?.cancel();
      monitor?.cancel();
      final msg = event['message']?.toString() ?? 'Perekaman terhenti.';
      setState(() {
        recording = false;
        busy = false;
        _recordingSeconds = 0;
        cameraError = msg;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Rekaman terhenti: $msg')),
      );
      return;
    }
    final count = (event['hands'] as num?)?.toInt();
    if (count == null) return;

    if (count >= 2) {
      _handDebounce?.cancel();
      if (_stableHandCount != count) {
        setState(() => _stableHandCount = count);
      }
      return;
    }

    _handDebounce?.cancel();
    _handDebounce = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      final wasWarning = _stableHandCount != null && _stableHandCount! < 2;
      if (_stableHandCount != count) {
        setState(() => _stableHandCount = count);
        if (recording && !wasWarning) {
          HapticFeedback.mediumImpact();
          _camera.invokeMethod<void>('playCue', {'type': 'hand_warn'}).catchError(
            (Object _) {},
          );
        }
      }
    });
  }

  @override
  void dispose() {
    _recordingTicker?.cancel();
    _handDebounce?.cancel();
    _perceptionSub?.cancel();
    monitor?.cancel();
    subscription?.cancel();
    if (defaultTargetPlatform == TargetPlatform.iOS && !recording) {
      _camera.invokeMethod<void>('stopPreview').catchError((Object _) {});
    }
    super.dispose();
  }

  Future<void> startPreview() async {
    setState(() => cameraError = null);
    try {
      final raw = await _camera.invokeMethod<dynamic>('startCamera');
      final caps = raw is Map ? Map<String, dynamic>.from(raw) : null;
      await refreshImu();
      if (mounted) {
        setState(() {
          _applyCameraCapabilities(caps);
          ready = true;
        });
      }
    } catch (e) {
      if (mounted) setState(() => cameraError = e.toString());
    }
  }

  Future<void> toggleRecording() async {
    if (busy) return;
    final stopping = recording;
    setState(() => busy = true);
    try {
      if (stopping) {
        _recordingTicker?.cancel();
        monitor?.cancel();
        final result = await _camera.invokeMapMethod<String, dynamic>(
          'stopRecording',
        );
        if (mounted && result != null) {
          setState(() {
            recording = false;
            busy = false;
            _recordingSeconds = 0;
          });
          // PopScope updates after rebuilding with the completed state.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) Navigator.pop(context, result);
          });
          return;
        }
      } else {
        for (var seconds = 3; seconds > 0; seconds--) {
          setState(() => countdown = seconds);
          _camera.invokeMethod<void>('playCue', {'type': 'tick'}).catchError(
            (Object _) {},
          );
          await Future<void>.delayed(const Duration(seconds: 1));
          if (!mounted || !landscape) return;
        }
        setState(() => countdown = 0);
        await _camera.invokeMethod('startRecording', {'metadata': widget.task});
        if (mounted) {
          _recordingTicker?.cancel();
          _recordingSeconds = 0;
          _recordingTicker = Timer.periodic(const Duration(seconds: 1), (_) {
            if (mounted && recording) {
              setState(() => _recordingSeconds++);
            }
          });
          setState(() => recording = true);
          await refreshImu();
          if (mounted && recording)
            monitor = Timer.periodic(
              const Duration(seconds: 1),
              (_) => refreshImu(),
            );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal memproses rekaman: $e')));
      }
    } finally {
      if (stopping) historyRevision.value++;
      if (mounted) {
        setState(() {
          countdown = 0;
          busy = false;
          if (stopping) recording = false;
        });
      }
    }
  }

  String get status {
    if (cameraError != null) return cameraError!;
    if (countdown > 0) return 'Bersiap merekam dalam $countdown';
    if (busy) return recording ? 'Menyimpan rekaman…' : 'Memulai rekaman…';
    if (recording) {
      final mins = (_recordingSeconds ~/ 60).toString().padLeft(2, '0');
      final secs = (_recordingSeconds % 60).toString().padLeft(2, '0');
      return 'Sedang merekam · $mins:$secs';
    }
    if (!ready) return 'Menyiapkan kamera…';
    return landscape
        ? widget.task['task_name'] as String
        : 'Putar perangkat ke landscape';
  }

  Widget _buildLensToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xCC0F172A),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _LensChip(
            label: wideLabel,
            selected: isWide,
            enabled: !busy && !(recording && wideMode == 'physical'),
            onTap: () => _switchLens(true),
          ),
          const SizedBox(width: 4),
          _LensChip(
            label: '1x',
            selected: !isWide,
            enabled: !busy && !(recording && wideMode == 'physical'),
            onTap: () => _switchLens(false),
          ),
        ],
      ),
    );
  }

  Widget _buildHandFramingBanner() {
    if (!ready || !handTrackingAvailable || _stableHandCount == null) {
      return const SizedBox.shrink();
    }
    final count = _stableHandCount!;
    final (bg, border, icon, text) = switch (count) {
      0 => (
        const Color(0xD9991B1B),
        Colors.redAccent,
        Icons.pan_tool_alt_outlined,
        'Tangan tidak terlihat · Silakan masukkan tangan ke dalam frame',
      ),
      1 => (
        const Color(0xD992400E),
        Colors.amberAccent,
        Icons.front_hand_outlined,
        '1 tangan terdeteksi · Pastikan kedua tangan terlihat',
      ),
      _ => (
        const Color(0xB3065F46),
        Colors.tealAccent,
        Icons.check_circle_outline_rounded,
        'Kedua tangan terlihat',
      ),
    };
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border.withValues(alpha: 0.7)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: Colors.white),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBackButton(BuildContext context) {
    if (recording || busy) return const SizedBox(width: 44, height: 44);
    return Material(
      color: const Color(0x990F172A),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: 'Kembali',
        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        onPressed: () => Navigator.maybePop(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const type = 'kamerakita/preview';
    final isLandscapeUi =
        MediaQuery.orientationOf(context) == Orientation.landscape || landscape;

    return PopScope(
      canPop: !recording && !busy,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: ColoredBox(
          color: Colors.black,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (defaultTargetPlatform == TargetPlatform.android)
                PlatformViewLink(
                  viewType: type,
                  surfaceFactory: (_, controller) => AndroidViewSurface(
                    controller: controller as AndroidViewController,
                    gestureRecognizers:
                        const <Factory<OneSequenceGestureRecognizer>>{},
                    hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                  ),
                  onCreatePlatformView: (params) =>
                      PlatformViewsService.initExpensiveAndroidView(
                          id: params.id,
                          viewType: type,
                          layoutDirection: TextDirection.ltr,
                        )
                        ..addOnPlatformViewCreatedListener(
                          params.onPlatformViewCreated,
                        )
                        ..addOnPlatformViewCreatedListener(
                          (_) => startPreview(),
                        )
                        ..create(),
                )
              else if (defaultTargetPlatform == TargetPlatform.iOS)
                UiKitView(
                  viewType: type,
                  layoutDirection: TextDirection.ltr,
                  creationParamsCodec: const StandardMessageCodec(),
                  onPlatformViewCreated: (_) => startPreview(),
                ),
              SafeArea(
                child: isLandscapeUi
                    ? Stack(
                        children: [
                          Positioned(
                            top: 8,
                            left: 12,
                            right: 148,
                            child: Row(
                              children: [
                                _buildBackButton(context),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xB30F172A),
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: Colors.white12,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          recording
                                              ? Icons.fiber_manual_record
                                              : sensorsReady
                                                  ? Icons.sensors
                                                  : Icons.info_outline,
                                          size: 14,
                                          color: recording
                                              ? Colors.redAccent
                                              : sensorsReady
                                                  ? Colors.tealAccent
                                                  : Colors.amberAccent,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            recording
                                                ? "$status · Aksel ${imu['accel_samples'] ?? 0} · Giro ${imu['gyro_samples'] ?? 0}"
                                                : "$status · ${sensorsReady ? 'IMU siap' : 'Cek IMU'}",
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                0,
                                148,
                                12,
                              ),
                              child: _buildHandFramingBanner(),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 14),
                              child: cameraError != null
                                  ? ElevatedButton(
                                      onPressed: startPreview,
                                      child: const Text('Coba lagi'),
                                    )
                                  : Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (ready && hasWide) ...[
                                          _buildLensToggle(),
                                          const SizedBox(height: 14),
                                        ],
                                        RecordingButton(
                                          ready: ready && sensorsReady,
                                          busy: busy,
                                          recording: recording,
                                          landscape: landscape,
                                          onPressed: toggleRecording,
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  12,
                                  6,
                                  12,
                                  8,
                                ),
                                child: Row(
                                  children: [
                                    _buildBackButton(context),
                                    const SizedBox(width: 10),
                                    const Text(
                                      'Preview kamera',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xCC0F172A),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      status,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      recording
                                          ? "IMU · Aksel ${imu['accel_samples'] ?? 0} · Giro ${imu['gyro_samples'] ?? 0}"
                                          : imu.isEmpty
                                              ? 'Memeriksa IMU…'
                                              : sensorsReady
                                                  ? 'IMU tersedia · Akselerometer dan giroskop'
                                                  : 'IMU tidak lengkap · Rekam dinonaktifkan',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: sensorsReady
                                            ? Colors.tealAccent
                                            : Colors.amberAccent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: _buildHandFramingBanner(),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.all(12),
                            child: cameraError != null
                                ? ElevatedButton(
                                    onPressed: startPreview,
                                    child: const Text('Coba lagi'),
                                  )
                                : Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (ready && hasWide) ...[
                                        _buildLensToggle(),
                                        const SizedBox(height: 10),
                                      ],
                                      RecordingButton(
                                        ready: ready && sensorsReady,
                                        busy: busy,
                                        recording: recording,
                                        landscape: landscape,
                                        onPressed: toggleRecording,
                                      ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LensChip extends StatelessWidget {
  const _LensChip({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? Colors.amberAccent : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: selected
                ? const Color(0xFF0F172A)
                : (enabled ? Colors.white : Colors.white38),
          ),
        ),
      ),
    );
  }
}
