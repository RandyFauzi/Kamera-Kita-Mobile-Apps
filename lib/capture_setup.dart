import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api_client.dart';
import 'capture_theme.dart';
import 'clear_glass.dart';
import 'contributor_profile.dart';
import 'language_settings.dart';
import 'pre_record_sop.dart';
import 'pusher_service.dart';
import 'recording.dart';
import 'task_catalog.dart';
import 'task_detail.dart';

class CaptureTasks extends StatefulWidget {
  const CaptureTasks({super.key, this.onOpenUpload});

  final VoidCallback? onOpenUpload;

  @override
  State<CaptureTasks> createState() => _CaptureTasksState();
}

class _CaptureTasksState extends State<CaptureTasks>
    with WidgetsBindingObserver {
  late Future<List<TaskDefinition>> _catalogFuture =
      TaskCatalogRepository.fetchTasks(
        forceRefresh: true,
        languageCode: appLanguageNotifier.value.code,
      );
  StreamSubscription<PusherEvent>? _pusherSub;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'Semua';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    appLanguageNotifier.addListener(_onLanguageChanged);
    _pusherSub = PusherService.instance.events.listen((event) {
      if (event.event == 'tasks.updated') {
        _refreshTasks();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _pusherSub?.cancel();
    appLanguageNotifier.removeListener(_onLanguageChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshTasks();
    }
  }

  void _onLanguageChanged() {
    _refreshTasks();
  }

  Future<void> _refreshTasks() async {
    final next = TaskCatalogRepository.fetchTasks(
      forceRefresh: true,
      languageCode: appLanguageNotifier.value.code,
    );
    if (mounted) setState(() => _catalogFuture = next);
    await next;
  }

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

    final config = await Navigator.push<PreRecordConfig>(
      context,
      MaterialPageRoute(
        builder: (_) => PreRecordSopFlow(
          task: selected,
          skipWizardSlides: profile.skipSop,
        ),
      ),
    );
    if (!context.mounted || config == null) return;
    if (config.skipMistakesReminder != profile.skipSop) {
      profile = profile.copyWith(skipSop: config.skipMistakesReminder);
      await ContributorProfileRepository.save(profile);
    }

    final currentUser = ApiClient.instance.currentUser;
    final task = <String, dynamic>{
      'task_id': selected.id,
      'category': selected.category,
      'task_name': selected.taskName,
      'team_name': selected.teamName,
      'mount': 'head_mount',
      'auto_start': config.autoStart,
      'auto_stop': config.autoStop,
      'duration_limit_minutes': config.durationMinutes,
      if (currentUser?['id'] != null)
        'owner_user_id': currentUser!['id'].toString(),
      if (currentUser?['email'] != null)
        'owner_email': currentUser!['email'].toString().trim().toLowerCase(),
      ...profile.toJson(),
      'narrated': false,
    };
    if (!context.mounted) return;
    final imu = kIsWeb
        ? const <String, dynamic>{'accelerometer': true, 'gyroscope': true}
        : await const MethodChannel('kamerakita.ai/camera_sensor')
              .invokeMapMethod<String, dynamic>('imuStatus')
              .catchError((Object _) => null);
    if (!context.mounted) return;

    final imuReady =
        imu != null && imu['accelerometer'] == true && imu['gyroscope'] == true;
    if (imuReady) {
      final result = await Navigator.push<Map<String, dynamic>>(
        context,
        MaterialPageRoute(builder: (_) => RecordTab(task: task)),
      );
      if (!context.mounted || result == null) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => RecordingHistory(
            highlightId: result['id'] as String?,
          ),
        ),
      );
      return;
    }

    await Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => _CaptureBrief(task: task)),
    );
  }

  void _showGuide(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tugas Hari Ini · KameraKita AI'),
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
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final items =
                    snapshot.data ?? TaskCatalogRepository.fallbackCatalog();
                final categories = <String>[
                  'Semua',
                  for (final t in items) t.category,
                ].toSet().toList();
                final activeCategory = categories.contains(_selectedCategory)
                    ? _selectedCategory
                    : 'Semua';
                final q = _searchQuery.trim().toLowerCase();
                final filteredItems = items.where((t) {
                  if (activeCategory != 'Semua' &&
                      t.category != activeCategory) {
                    return false;
                  }
                  if (q.isEmpty) return true;
                  return t.taskName.toLowerCase().contains(q) ||
                      t.category.toLowerCase().contains(q) ||
                      (t.description ?? '').toLowerCase().contains(q);
                }).toList();
                return RefreshIndicator(
                  onRefresh: _refreshTasks,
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
                      Row(
                        children: [
                          const Icon(
                            Icons.access_time_filled_rounded,
                            size: 16,
                            color: brandDeepBlue,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            TaskCatalogRepository.lastFetchFromServer
                                ? '${items.length} tugas aktif · Tersinkronisasi'
                                : '4 jam · Mode offline',
                            style: const TextStyle(
                              color: brandMuted,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _searchController,
                        onChanged: (value) =>
                            setState(() => _searchQuery = value),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Cari tugas atau kategori…',
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: brandMuted,
                          ),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    color: brandMuted,
                                  ),
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: brandLine.withValues(alpha: 0.9),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16),
                            borderSide: BorderSide(
                              color: brandLine.withValues(alpha: 0.9),
                            ),
                          ),
                        ),
                      ),
                      if (categories.length > 2) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: categories.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final cat = categories[idx];
                              final selected = cat == activeCategory;
                              return ChoiceChip(
                                label: Text(cat),
                                selected: selected,
                                showCheckmark: false,
                                onSelected: (_) => setState(
                                  () => _selectedCategory = cat,
                                ),
                                labelStyle: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: selected ? Colors.white : brandInk,
                                ),
                                selectedColor: brandBlue,
                                backgroundColor: Colors.white,
                                side: BorderSide(
                                  color: selected
                                      ? brandBlue
                                      : brandLine.withValues(alpha: 0.9),
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      if (filteredItems.isEmpty)
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: brandLine.withValues(alpha: 0.8),
                            ),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.search_off_rounded,
                                size: 36,
                                color: brandMuted,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Tugas tidak ditemukan',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: brandInk,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Coba kata kunci lain atau tampilkan semua kategori.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: brandMuted,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextButton(
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() {
                                    _searchQuery = '';
                                    _selectedCategory = 'Semua';
                                  });
                                },
                                child: const Text('Reset pencarian'),
                              ),
                            ],
                          ),
                        ),
                      for (final task in filteredItems)
                        Padding(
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
                                      Text(
                                        task.taskName,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          height: 1.28,
                                          fontWeight: FontWeight.w700,
                                          color: brandInk,
                                        ),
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
                        ),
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
      : const MethodChannel('kamerakita.ai/camera_sensor')
            .invokeMapMethod<String, dynamic>('imuStatus');

  Future<void> openCamera() async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(builder: (_) => RecordTab(task: widget.task)),
    );
    if (!mounted || result == null) return;
    await Navigator.pushReplacement<void, void>(
      context,
      MaterialPageRoute(
        builder: (_) => RecordingHistory(
          highlightId: result['id'] as String?,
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
