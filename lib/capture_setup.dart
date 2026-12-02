import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'clip_review.dart';
import 'capture_theme.dart';
import 'clear_glass.dart';
import 'recording.dart';
import 'task_metadata.dart';

class CaptureTasks extends StatefulWidget {
  const CaptureTasks({super.key, this.onOpenUpload});

  final VoidCallback? onOpenUpload;

  @override
  State<CaptureTasks> createState() => _CaptureTasksState();
}

class _CaptureTasksState extends State<CaptureTasks> {
  final Map<String, int> _activityIndex = {
    'Repairs and DIY': 5, // Woodworking
  };

  static const _estimates = [10, 15, 20, 12, 15, 10];

  Future<void> prepare(
    BuildContext context,
    String category,
    String activity,
  ) async {
    final task = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => TaskForm(
          initial: {'category': category, 'task_name': activity},
          submitLabel: 'Lanjut ke SOP',
        ),
      ),
    );
    if (!context.mounted || task == null) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => _CaptureBrief(task: task)),
    );
  }

  void _cycleActivity(String category, int count) {
    setState(() {
      _activityIndex[category] = ((_activityIndex[category] ?? 0) + 1) % count;
    });
  }

  void _showGuide(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tugas Hari Ini · Pilot 1618'),
        content: const Text(
          'Pilih tugas yang ingin direkam, lengkapi metadata lokasi dan perangkat, lalu ikuti SOP sebelum membuka kamera. Ketuk ikon segarkan pada kartu untuk mengganti aktivitas di kategori tersebut.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final entries = activities.entries.toList();
    return AmbientGlassBackdrop(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          titleSpacing: 20,
          title: const KameraKitaBrandTitle(),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: CircleHeaderButton(
                icon: Icons.cloud_upload_rounded,
                tooltip: 'Riwayat & Pengiriman',
                onPressed: widget.onOpenUpload ?? () {},
              ),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 112),
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'Tugas Hari Ini',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () => _showGuide(context),
                      borderRadius: BorderRadius.circular(20),
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Icon(
                          Icons.info_rounded,
                          size: 22,
                          color: brandBlue,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Row(
                  children: [
                    Icon(
                      Icons.access_time_filled_rounded,
                      size: 16,
                      color: brandDeepBlue,
                    ),
                    SizedBox(width: 6),
                    Text(
                      '4 jam',
                      style: TextStyle(
                        color: brandMuted,
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                for (final (index, entry) in entries.indexed) ...[
                  Builder(
                    builder: (context) {
                      final options = entry.value.split('|');
                      final currentIdx =
                          (_activityIndex[entry.key] ?? 0) % options.length;
                      final activity = options[currentIdx];
                      final minutes = _estimates[index % _estimates.length];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: brandLine.withValues(alpha: 0.8),
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: brandInk.withValues(alpha: 0.045),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            borderRadius: BorderRadius.circular(20),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: () =>
                                  prepare(context, entry.key, activity),
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  18,
                                  16,
                                  14,
                                  16,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Text(
                                            activity,
                                            style: const TextStyle(
                                              fontSize: 17,
                                              height: 1.28,
                                              fontWeight: FontWeight.w700,
                                              color: brandInk,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton(
                                          tooltip: 'Ganti aktivitas',
                                          visualDensity: VisualDensity.compact,
                                          padding: EdgeInsets.zero,
                                          constraints: const BoxConstraints(
                                            minWidth: 32,
                                            minHeight: 32,
                                          ),
                                          onPressed: () => _cycleActivity(
                                            entry.key,
                                            options.length,
                                          ),
                                          icon: const Icon(
                                            Icons.refresh_rounded,
                                            size: 20,
                                            color: brandMuted,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      entry.key,
                                      style: const TextStyle(
                                        fontSize: 13.5,
                                        color: brandMuted,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.access_time_filled_rounded,
                                          size: 16,
                                          color: brandBlue,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          'Perkiraan $minutes mnt',
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                            color: brandInk,
                                          ),
                                        ),
                                        const Spacer(),
                                        const Icon(
                                          Icons.chevron_right_rounded,
                                          size: 22,
                                          color: brandMuted,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CaptureBrief extends StatefulWidget {
  const _CaptureBrief({required this.task});
  final Map<String, dynamic> task;

  @override
  State<_CaptureBrief> createState() => _CaptureBriefState();
}

class _CaptureBriefState extends State<_CaptureBrief> {
  late Future<Map<String, dynamic>?> check = readImu();

  Future<Map<String, dynamic>?> readImu() => kIsWeb
      ? Future.value({'accelerometer': true, 'gyroscope': true})
      : clipChannel.invokeMapMethod<String, dynamic>('imuStatus');

  Future<void> openCamera() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => RecordTab(task: widget.task)),
    );
    if (!mounted || result == null) return;
    await Navigator.pushReplacement<void, void>(
      context,
      MaterialPageRoute(
        builder: (_) => ClipReview(
          id: result['id'] as String,
          directory: result['directory'] as String,
          justRecorded: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Persiapan rekaman')),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const CaptureProgress(step: 2),
            const SizedBox(height: 18),
            Text(
              widget.task['task_name'] as String,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(widget.task['category'] as String),
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: [
                  const ListTile(
                    leading: Icon(Icons.sensors),
                    title: Text('Cek IMU'),
                    subtitle: Text(
                      'Kedua sensor diperlukan untuk membuat CSV IMU.',
                    ),
                  ),
                  FutureBuilder(
                    future: check,
                    builder: (context, snapshot) {
                      if (snapshot.connectionState != ConnectionState.done) {
                        return const ListTile(
                          title: Text('Memeriksa sensor…'),
                          trailing: CircularProgressIndicator(),
                        );
                      }
                      final imu = snapshot.data;
                      if (imu == null)
                        return const ListTile(
                          title: Text('Status sensor belum tersedia.'),
                        );
                      return Column(
                        children: [
                          for (final (key, label) in [
                            ('accelerometer', 'Akselerometer'),
                            ('gyroscope', 'Giroskop'),
                          ])
                            ListTile(
                              title: Text(label),
                              subtitle: Text(
                                imu[key] == true
                                    ? 'Tersedia'
                                    : 'Tidak tersedia',
                              ),
                              trailing: Icon(
                                imu[key] == true
                                    ? Icons.check_circle_outline
                                    : Icons.error_outline,
                                color: imu[key] == true
                                    ? const Color(0xFF047857)
                                    : Theme.of(context).colorScheme.error,
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'SOP sebelum rekam',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.videocam_outlined),
              title: Text('Pasang kamera di kepala'),
              subtitle: Text(
                'Bersihkan lensa, siapkan cahaya, dan cek kedua tangan serta area kerja di preview.',
              ),
            ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.timer_outlined),
              title: Text('Rekam tugas utuh selama 1–20 menit'),
              subtitle: Text(
                'Mulai sebelum tindakan pertama dan akhiri setelah tugas selesai. Target video MP4 minimal 1080p pada 30 atau 60 FPS konstan.',
              ),
            ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.privacy_tip_outlined),
              title: Text('Periksa privasi dan consent'),
              subtitle: Text(
                'Jauhkan data pribadi dari gambar dan audio. Siapkan persetujuan tertulis untuk orang lain yang terlihat.',
              ),
            ),
            FutureBuilder(
              future: check,
              builder: (context, snapshot) {
                final imu = snapshot.data;
                if (imu?['accelerometer'] == true &&
                    imu?['gyroscope'] == true &&
                    snapshot.connectionState == ConnectionState.done) {
                  return FilledButton.icon(
                    onPressed: openCamera,
                    icon: const Icon(Icons.videocam),
                    label: const Text('Buka kamera'),
                  );
                }
                return OutlinedButton(
                  onPressed: snapshot.connectionState == ConnectionState.done
                      ? () => setState(() {
                          check = readImu();
                        })
                      : null,
                  child: const Text('Cek ulang IMU'),
                );
              },
            ),
          ],
        ),
      ),
    ),
  );
}
