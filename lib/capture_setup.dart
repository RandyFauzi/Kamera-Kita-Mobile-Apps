import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'clip_review.dart';
import 'capture_theme.dart';
import 'clear_glass.dart';
import 'contributor_profile.dart';
import 'language_settings.dart';
import 'pre_record_sop.dart';
import 'recording.dart';
import 'task_catalog.dart';
import 'task_detail.dart';

class CaptureTasks extends StatefulWidget {
  const CaptureTasks({super.key, this.onOpenUpload});

  final VoidCallback? onOpenUpload;

  @override
  State<CaptureTasks> createState() => _CaptureTasksState();
}

class _CaptureTasksState extends State<CaptureTasks> {
  late Future<List<TaskDefinition>> _catalogFuture =
      TaskCatalogRepository.fetchTasks(
        languageCode: appLanguageNotifier.value.code,
      );
  final Map<String, int> _activityIndex = {
    'Repairs and DIY': 5, // Woodworking
  };

  Future<void> prepare(BuildContext context, TaskDefinition selected) async {
    bool startSop = false;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (detailCtx) => TaskDetailScreen(
          task: selected,
          onStartRecord: () {
            startSop = true;
            Navigator.pop(detailCtx);
          },
        ),
      ),
    );
    if (!context.mounted || !startSop) return;

    var profile = ContributorProfileRepository.notifier.value;
    if (!profile.isComplete) {
      final filled = await showContributorProfileSheet(
        context,
        initial: profile,
        title: 'Lokasi & Profil Kerja',
        submitLabel: 'Simpan & Lanjut',
      );
      if (!context.mounted || filled == null || !filled.isComplete) return;
      profile = filled;
    }

    PreRecordConfig? config;
    if (!profile.skipSop) {
      config = await Navigator.push<PreRecordConfig>(
        context,
        MaterialPageRoute(builder: (_) => PreRecordSopFlow(task: selected)),
      );
      if (!context.mounted || config == null) return;
      if (config.skipMistakesReminder) {
        profile = profile.copyWith(skipSop: true);
        await ContributorProfileRepository.save(profile);
      }
    }

    final task = <String, dynamic>{
      'task_id': selected.id,
      'category': selected.category,
      'task_name': selected.taskName,
      'team_name': selected.teamName,
      'auto_start': config?.autoStart ?? true,
      'auto_stop': config?.autoStop ?? true,
      'duration_limit_minutes':
          config?.durationMinutes ?? selected.maxDurationMinutes,
      ...profile.toJson(),
      'narrated': false,
    };
    if (!context.mounted) return;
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
          'Pilih tugas yang ingin direkam untuk melihat langkah & larangan, ikuti panduan SOP pra-rekam, lengkapi metadata, lalu cek sensor IMU sebelum membuka kamera.',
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
            child: FutureBuilder<List<TaskDefinition>>(
              future: _catalogFuture,
              builder: (context, snapshot) {
                final items =
                    snapshot.data ?? TaskCatalogRepository.fallbackCatalog();
                final grouped = <String, List<TaskDefinition>>{};
                for (final item in items) {
                  grouped.putIfAbsent(item.category, () => []).add(item);
                }
                final entries = grouped.entries.toList();
                return RefreshIndicator(
                  onRefresh: () async {
                    final next = TaskCatalogRepository.fetchTasks(
                      forceRefresh: true,
                      languageCode: appLanguageNotifier.value.code,
                    );
                    setState(() => _catalogFuture = next);
                    await next;
                  },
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
                      for (final entry in entries) ...[
                        Builder(
                          builder: (context) {
                            final options = entry.value;
                            final currentIdx =
                                (_activityIndex[entry.key] ?? 0) %
                                options.length;
                            final task = options[currentIdx];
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
                                    onTap: () => prepare(context, task),
                                    child: Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        18,
                                        16,
                                        14,
                                        16,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  task.taskName,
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
                                                visualDensity:
                                                    VisualDensity.compact,
                                                padding: EdgeInsets.zero,
                                                constraints:
                                                    const BoxConstraints(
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
                                            task.category,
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
                                                'Perkiraan ${task.estimatedMinutes} mnt',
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
                );
              },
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
            const SizedBox(height: 12),
            ValueListenableBuilder<ContributorProfile>(
              valueListenable: ContributorProfileRepository.notifier,
              builder: (context, profile, _) => Card(
                child: ListTile(
                  leading: const Icon(Icons.place_outlined, color: brandBlue),
                  title: Text(
                    profile.isComplete
                        ? profile.summaryLabel
                        : 'Profil kerja belum lengkap',
                  ),
                  subtitle: const Text('Lokasi & peran perekam aktif'),
                  trailing: TextButton(
                    onPressed: () async {
                      final updated = await showContributorProfileSheet(
                        context,
                        initial: profile,
                        title: 'Ubah Lokasi & Profil Kerja',
                        submitLabel: 'Simpan',
                      );
                      if (updated != null && mounted) {
                        setState(() {
                          widget.task.addAll(updated.toJson());
                        });
                      }
                    },
                    child: const Text('Ubah'),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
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
