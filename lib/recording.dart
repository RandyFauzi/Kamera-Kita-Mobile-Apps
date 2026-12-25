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

  Future<void> _confirmAndDeleteClip(
    BuildContext context,
    Map<String, dynamic> clip,
  ) async {
    final id = clip['id'] as String?;
    if (id == null || id.isEmpty) return;
    final taskName = clip['task'] as String? ?? 'Rekaman';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus rekaman?'),
        content: Text(
          'Rekaman "$taskName" belum diunggah ke server. Menghapusnya akan membuang berkas video & sensor dari perangkat ini secara permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFB91C1C),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await _camera.invokeMethod<bool>('deleteClip', {'id': id});
      historyRevision.value++;
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Rekaman berhasil dihapus.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus rekaman: $e')),
        );
      }
    }
  }

  static String _formatDurationVerbose(int? ms) {
    if (ms == null || ms <= 0) return '—';
    final totalSec = ms ~/ 1000;
    final mins = totalSec ~/ 60;
    final secs = totalSec % 60;
    if (mins == 0) return '$secs detik';
    if (secs == 0) return '$mins menit';
    return '$mins mnt $secs dtk';
  }

  void _showUploadedClipSheet(
    BuildContext context,
    Map<String, dynamic> clip,
    ServerClipStatus? serverClip,
  ) {
    final taskName = clip['task'] as String? ?? 'Rekaman';
    final id = clip['id'] as String? ?? '';
    final shortRef = id.length >= 8
        ? '#${id.substring(0, 8).toUpperCase()}'
        : (id.isNotEmpty ? '#${id.toUpperCase()}' : '—');
    final timeMs = (clip['time'] as num?)?.toInt() ?? 0;
    final date = timeMs > 0 ? DateTime.fromMillisecondsSinceEpoch(timeMs) : null;
    final durationLabel = _formatDurationVerbose(
      (clip['duration_ms'] as num?)?.toInt(),
    );
    final qcStatus = serverClip?.qcStatus ?? 'pending';
    final reason = serverClip?.reason?.trim();

    final (statusIcon, statusColor, statusBg, statusTitle, statusDesc) =
        switch (qcStatus) {
      'approved' => (
        Icons.verified_rounded,
        const Color(0xFF15803D),
        const Color(0xFFDCFCE7),
        'Disetujui',
        'Rekaman lolos peninjauan dan sudah masuk hitungan jam disetujui.',
      ),
      'revision_requested' => (
        Icons.edit_note_rounded,
        const Color(0xFFB45309),
        const Color(0xFFFEF3C7),
        'Perlu Revisi',
        'Tim review memberikan catatan untuk perbaikan pada rekaman berikutnya.',
      ),
      'rejected' => (
        Icons.cancel_rounded,
        const Color(0xFFB91C1C),
        const Color(0xFFFEE2E2),
        'Ditolak',
        'Rekaman ini belum memenuhi kriteria penilaian tugas.',
      ),
      _ => (
        Icons.hourglass_top_rounded,
        brandBlue,
        brandSky,
        'Sedang Ditinjau',
        'Rekaman sudah aman diterima. Tim kami sedang melakukan peninjauan.',
      ),
    };

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(statusIcon, color: statusColor, size: 24),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            statusTitle,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: statusColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            statusDesc,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: statusColor.withValues(alpha: 0.9),
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (reason != null && reason.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFFECACA)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Catatan Tim Review',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF991B1B),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        reason,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF7F1D1D),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: brandLine.withValues(alpha: 0.8)),
                ),
                child: Column(
                  children: [
                    _SheetInfoRow(
                      icon: Icons.work_outline_rounded,
                      label: 'Tugas',
                      value: taskName,
                    ),
                    const Divider(height: 18),
                    _SheetInfoRow(
                      icon: Icons.timer_outlined,
                      label: 'Durasi',
                      value: durationLabel,
                    ),
                    if (date != null) ...[
                      const Divider(height: 18),
                      _SheetInfoRow(
                        icon: Icons.schedule_rounded,
                        label: 'Waktu kirim',
                        value:
                            '${MaterialLocalizations.of(context).formatShortDate(date)} · ${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(date))}',
                      ),
                    ],
                    if (id.isNotEmpty) ...[
                      const Divider(height: 18),
                      Row(
                        children: [
                          const Icon(
                            Icons.tag_rounded,
                            size: 18,
                            color: brandMuted,
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'Referensi',
                            style: TextStyle(
                              fontSize: 13,
                              color: brandMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            shortRef,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: brandInk,
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () async {
                              await Clipboard.setData(ClipboardData(text: id));
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Kode referensi disalin'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              }
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.copy_rounded,
                                size: 16,
                                color: brandBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Tutup'),
              ),
            ],
          ),
        ),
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
                                  ].join(' · '),
                                ),
                                trailing: isUploaded
                                    ? const Icon(
                                        Icons.chevron_right_rounded,
                                        color: Color(0xFF94A3B8),
                                      )
                                    : IconButton(
                                        tooltip: 'Detail dan QC',
                                        icon: const Icon(
                                          Icons.fact_check_outlined,
                                        ),
                                        onPressed: up.isBusy
                                            ? null
                                            : () async {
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
                                      ),
                                onTap: () async {
                                  if (isUploaded || !isLocal) {
                                    _showUploadedClipSheet(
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
                                        children: [
                                          if (isLocal)
                                            TextButton.icon(
                                              style: TextButton.styleFrom(
                                                foregroundColor:
                                                    const Color(0xFFB91C1C),
                                              ),
                                              onPressed: () =>
                                                  _confirmAndDeleteClip(
                                                    context,
                                                    clip,
                                                  ),
                                              icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                size: 18,
                                              ),
                                              label: const Text('Hapus'),
                                            ),
                                          const Spacer(),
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
                                          TextButton.icon(
                                            style: TextButton.styleFrom(
                                              foregroundColor:
                                                  const Color(0xFFB91C1C),
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                  ),
                                            ),
                                            onPressed: () =>
                                                _confirmAndDeleteClip(
                                                  context,
                                                  clip,
                                                ),
                                            icon: const Icon(
                                              Icons.delete_outline_rounded,
                                              size: 18,
                                            ),
                                            label: const Text('Hapus'),
                                          ),
                                          const SizedBox(width: 4),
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
  static const int _autoStartSeconds = 5;

  bool get autoStartEnabled => widget.task['auto_start'] != false;
  bool get autoStopEnabled => widget.task['auto_stop'] != false;
  int get durationLimitMinutes =>
      ((widget.task['duration_limit_minutes'] as num?)?.toInt() ?? 20)
          .clamp(1, 120);
  int get targetDurationSeconds => durationLimitMinutes * 60;
  // Stop 2 seconds early when auto-stop is active so H.264/MP4 encoder flush
  // never pushes the final file past the strict 20-minute (1200s) ceiling.
  int get effectiveAutoStopSeconds =>
      targetDurationSeconds > 10 ? targetDurationSeconds - 2 : targetDurationSeconds;
  bool get _handsInFrame => (_stableHandCount ?? 0) >= 2;

  int _recordingSeconds = 0;
  Timer? _recordingTicker;
  Timer? _countdownTimer;
  bool _autoCountdownActive = false;
  int _countdownGeneration = 0;
  int _countdownTotal = _autoStartSeconds;
  DateTime? _lastHandWarnAt;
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
        if (!mounted) return;
        final nextLandscape =
            state == 'LANDSCAPE_LEFT' || state == 'LANDSCAPE_RIGHT';
        if (landscape != nextLandscape) {
          setState(() => landscape = nextLandscape);
          if (!nextLandscape && countdown > 0) {
            _cancelCountdown();
          } else if (nextLandscape) {
            _maybeTriggerAutoStart();
          }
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

  void _maybeTriggerAutoStart() {
    if (!mounted) return;
    if (!autoStartEnabled || !handTrackingAvailable) return;
    if (!ready || !sensorsReady || !landscape) return;
    if (recording || busy || countdown > 0 || _autoCountdownActive) return;
    if (!_handsInFrame) return;
    _beginCountdown(seconds: _autoStartSeconds, auto: true);
  }

  Future<void> _beginCountdown({required int seconds, required bool auto}) async {
    _countdownTimer?.cancel();
    final gen = ++_countdownGeneration;
    setState(() {
      _autoCountdownActive = auto;
      _countdownTotal = seconds;
      countdown = seconds;
    });

    if (auto) {
      HapticFeedback.lightImpact();
      try {
        await _camera
            .invokeMethod<void>('speak', {
              'text': 'Perekaman akan dimulai dalam lima detik',
              'lang': 'id-ID',
            })
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
      if (!mounted ||
          gen != _countdownGeneration ||
          !_autoCountdownActive ||
          !landscape ||
          recording ||
          busy) {
        return;
      }
      _camera.invokeMethod<void>('playCountdownAudio').catchError((Object _) {});
    } else {
      _camera.invokeMethod<void>('playCue', {'type': 'tick'}).catchError(
        (Object _) {},
      );
    }

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || gen != _countdownGeneration || !landscape || recording || busy) {
        _cancelCountdown();
        return;
      }
      final next = countdown - 1;
      if (next <= 0) {
        timer.cancel();
        _countdownTimer = null;
        setState(() {
          countdown = 0;
          _autoCountdownActive = false;
        });
        unawaited(_startRecordingNow());
      } else {
        setState(() => countdown = next);
        HapticFeedback.selectionClick();
        if (!auto) {
          _camera.invokeMethod<void>('playCue', {'type': 'tick'}).catchError(
            (Object _) {},
          );
        }
      }
    });
  }

  void _cancelCountdown() {
    _countdownGeneration++;
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _camera.invokeMethod<void>('stopSpeaking').catchError((Object _) {});
    _camera.invokeMethod<void>('stopCountdownAudio').catchError((Object _) {});
    if (mounted && (countdown != 0 || _autoCountdownActive)) {
      setState(() {
        countdown = 0;
        _autoCountdownActive = false;
      });
    }
  }

  void _onPerceptionEvent(dynamic event) {
    if (!mounted || event is! Map) return;
    if (event['event'] == 'recording_error') {
      _cancelCountdown();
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
      _maybeTriggerAutoStart();
      return;
    }

    _handDebounce?.cancel();
    _handDebounce = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      final wasWarning = _stableHandCount != null && _stableHandCount! < 2;
      if (_stableHandCount != count) {
        setState(() => _stableHandCount = count);
      }
      if (_autoCountdownActive) {
        _cancelCountdown();
      }
      if (recording && !wasWarning) {
        final now = DateTime.now();
        if (_lastHandWarnAt == null ||
            now.difference(_lastHandWarnAt!).inSeconds >= 5) {
          _lastHandWarnAt = now;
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
    _countdownTimer?.cancel();
    _recordingTicker?.cancel();
    _handDebounce?.cancel();
    _perceptionSub?.cancel();
    monitor?.cancel();
    subscription?.cancel();
    _camera.invokeMethod<void>('stopSpeaking').catchError((Object _) {});
    _camera.invokeMethod<void>('stopCountdownAudio').catchError((Object _) {});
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
        _maybeTriggerAutoStart();
      }
    } catch (e) {
      if (mounted) setState(() => cameraError = e.toString());
    }
  }

  Future<void> _startRecordingNow() async {
    if (busy || recording || !landscape) return;
    setState(() => busy = true);
    try {
      await _camera.invokeMethod('startRecording', {'metadata': widget.task});
      if (mounted) {
        _recordingTicker?.cancel();
        _recordingSeconds = 0;
        _lastHandWarnAt = null;
        _recordingTicker = Timer.periodic(const Duration(seconds: 1), (_) {
          if (!mounted || !recording) return;
          final nextSec = _recordingSeconds + 1;
          setState(() => _recordingSeconds = nextSec);
          if (autoStopEnabled && nextSec >= effectiveAutoStopSeconds && !busy) {
            _recordingTicker?.cancel();
            unawaited(_stopRecordingNow(autoStopped: true));
          }
        });
        setState(() => recording = true);
        await refreshImu();
        if (mounted && recording) {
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
        ).showSnackBar(SnackBar(content: Text('Gagal memulai rekaman: $e')));
      }
    } finally {
      if (mounted) {
        setState(() {
          countdown = 0;
          _autoCountdownActive = false;
          busy = false;
        });
      }
    }
  }

  Future<void> _stopRecordingNow({bool autoStopped = false}) async {
    if (busy || !recording) return;
    setState(() => busy = true);
    try {
      _recordingTicker?.cancel();
      monitor?.cancel();
      final result = await _camera.invokeMapMethod<String, dynamic>(
        'stopRecording',
      );
      if (autoStopped) {
        _camera
            .invokeMethod<void>('speak', {
              'text': 'Waktu perekaman selesai, video tersimpan',
              'lang': 'id-ID',
            })
            .catchError((Object _) {});
      }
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
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Gagal menyimpan rekaman: $e')));
      }
    } finally {
      historyRevision.value++;
      if (mounted) {
        setState(() {
          countdown = 0;
          _autoCountdownActive = false;
          busy = false;
          recording = false;
        });
      }
    }
  }

  Future<void> toggleRecording() async {
    if (busy) return;
    if (recording) {
      await _stopRecordingNow(autoStopped: false);
      return;
    }
    if (countdown > 0) {
      _cancelCountdown();
      return;
    }
    if (!ready || !sensorsReady || !landscape) return;
    _beginCountdown(seconds: 3, auto: false);
  }

  static String _formatClock(int totalSeconds) {
    final mins = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final secs = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  String get status {
    if (cameraError != null) return cameraError!;
    if (countdown > 0) return 'Bersiap merekam dalam $countdown';
    if (busy) return recording ? 'Menyimpan rekaman…' : 'Memulai rekaman…';
    if (recording) {
      return 'Sedang merekam · ${_formatClock(_recordingSeconds)}';
    }
    if (!ready) return 'Menyiapkan kamera…';
    return landscape
        ? (widget.task['task_name'] as String? ?? 'Rekaman')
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

  Widget _buildCompactLensButton() {
    final enabled = !busy && !(recording && wideMode == 'physical');
    final label = isWide ? wideLabel : '1x';
    return GestureDetector(
      onTap: enabled ? () => _switchLens(!isWide) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: const Color(0xCC111318),
          shape: BoxShape.circle,
          border: Border.all(
            color: enabled ? Colors.white24 : Colors.white10,
            width: 1.2,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w800,
            color: enabled ? const Color(0xFFFACC15) : Colors.white38,
          ),
        ),
      ),
    );
  }

  Widget _buildCenterAutoStartOverlay() {
    final taskName = (widget.task['task_name'] as String?) ?? 'Rekaman';
    final handsReady = _handsInFrame;
    final handColor = handsReady ? const Color(0xFF22C55E) : Colors.white;
    final progressValue = countdown > 0
        ? ((_countdownTotal - countdown + 1) / _countdownTotal).clamp(0.0, 1.0)
        : 1.0;

    final String instruction;
    if (!sensorsReady) {
      instruction = 'Memeriksa sensor IMU…';
    } else if (countdown > 0 && _autoCountdownActive) {
      instruction = 'Tahan kedua tangan di dalam bingkai $countdown detik lagi';
    } else if (countdown > 0) {
      instruction = 'Perekaman dimulai dalam $countdown detik…';
    } else if (autoStartEnabled && handTrackingAvailable) {
      instruction = 'Kami akan mulai otomatis saat kedua tangan terlihat';
    } else {
      instruction = 'Tekan tombol rekam untuk memulai';
    }

    final String modeBadge = [
      if (autoStartEnabled && handTrackingAvailable)
        'Auto-start aktif'
      else
        'Mode manual',
      if (autoStopEnabled) 'Auto-stop ${durationLimitMinutes}m',
    ].join(' · ');

    return IgnorePointer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 96,
            height: 96,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    color: const Color(0x8814161E),
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(
                  width: 92,
                  height: 92,
                  child: CircularProgressIndicator(
                    value: progressValue,
                    strokeWidth: 4.5,
                    backgroundColor: Colors.white24,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      handsReady
                          ? const Color(0xFF60A5FA)
                          : const Color(0xFF6366F1).withValues(alpha: 0.85),
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Transform.flip(
                      flipX: true,
                      child: Icon(
                        Icons.back_hand_rounded,
                        size: 26,
                        color: handColor,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.back_hand_rounded,
                      size: 26,
                      color: handColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Container(
            constraints: const BoxConstraints(maxWidth: 290),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              color: const Color(0xDC14161E),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'TASK',
                  style: TextStyle(
                    fontSize: 10.5,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  taskName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  instruction,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: Color(0xFFE2E8F0),
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  modeBadge,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF60A5FA),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordingTopRightHud() {
    final taskName = (widget.task['task_name'] as String?) ?? 'Rekaman';
    final handsMissing =
        handTrackingAvailable && _stableHandCount != null && _stableHandCount! < 2;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 240),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: const Color(0xCC14161E),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white12),
          ),
          child: Text(
            taskName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xD914161E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.white12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _formatClock(_recordingSeconds),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  fontFeatures: [FontFeature.tabularFigures()],
                  height: 1.05,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                autoStopEnabled
                    ? '/ ${_formatClock(targetDurationSeconds)}'
                    : 'Mode manual',
                style: const TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        if (handsMissing) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xE6EA7C1F),
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline_rounded, size: 15, color: Colors.white),
                SizedBox(width: 6),
                Text(
                  'Jaga kedua tangan terlihat di bingkai',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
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
      color: const Color(0xB314161E),
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: 'Kembali',
        icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
        onPressed: () {
          _cancelCountdown();
          Navigator.maybePop(context);
        },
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
                            top: 10,
                            left: 14,
                            child: _buildBackButton(context),
                          ),
                          if (cameraError != null)
                            Center(
                              child: Container(
                                padding: const EdgeInsets.all(18),
                                decoration: BoxDecoration(
                                  color: const Color(0xE614161E),
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      cameraError!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    FilledButton(
                                      onPressed: startPreview,
                                      child: const Text('Coba lagi'),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          else if (!recording && ready)
                            Center(child: _buildCenterAutoStartOverlay())
                          else if (recording)
                            Positioned(
                              top: 12,
                              right: 16,
                              child: _buildRecordingTopRightHud(),
                            ),
                          if (cameraError == null)
                            Positioned(
                              right: 16,
                              bottom: 16,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (ready && hasWide) ...[
                                    _buildCompactLensButton(),
                                    const SizedBox(height: 14),
                                  ],
                                  _ShutterButton(
                                    ready: ready && sensorsReady && landscape,
                                    busy: busy,
                                    recording: recording,
                                    countingDown: countdown > 0,
                                    onPressed: toggleRecording,
                                  ),
                                ],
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
                                                  ? 'IMU tersedia · Putar HP ke landscape untuk merekam'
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

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({
    required this.ready,
    required this.busy,
    required this.recording,
    required this.countingDown,
    required this.onPressed,
  });

  final bool ready;
  final bool busy;
  final bool recording;
  final bool countingDown;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final enabled = !busy && (recording || ready || countingDown);
    return Semantics(
      button: true,
      label: recording ? 'Stop' : 'Rekam',
      child: GestureDetector(
        onTap: enabled ? onPressed : null,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: enabled ? 1.0 : 0.45,
          child: Container(
            width: 68,
            height: 68,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
            ),
            child: busy
                ? const Center(
                    child: SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    ),
                  )
                : AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      color: recording
                          ? const Color(0xFFEF4444)
                          : Colors.white,
                      shape: BoxShape.circle,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _SheetInfoRow extends StatelessWidget {
  const _SheetInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: brandMuted),
        const SizedBox(width: 10),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: brandMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: brandInk,
            ),
          ),
        ),
      ],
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
