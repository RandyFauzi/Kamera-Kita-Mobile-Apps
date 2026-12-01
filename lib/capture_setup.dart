import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'clip_review.dart';
import 'capture_theme.dart';
import 'recording.dart';
import 'task_metadata.dart';

class CaptureTasks extends StatelessWidget {
  const CaptureTasks({super.key});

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

  static const icons = [
    Icons.handyman_outlined,
    Icons.design_services_outlined,
    Icons.precision_manufacturing_outlined,
    Icons.palette_outlined,
    Icons.devices_outlined,
    Icons.restaurant_outlined,
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.asset(
              'assets/kamerakita-mark.png',
              width: 32,
              height: 32,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(width: 10),
          const Text.rich(
            TextSpan(
              text: 'KameraKita',
              style: TextStyle(fontWeight: FontWeight.w800),
              children: [
                TextSpan(
                  text: ' AI',
                  style: TextStyle(color: brandBlue),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            const CaptureProgress(step: 0),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0F2E52), Color(0xFF075985)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Pilot 1618',
                        style: TextStyle(
                          color: Color(0xFFFDE047),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Pilih tugas',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(color: Colors.white),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Pilih aktivitas, lengkapi metadata, lalu cek SOP sebelum membuka kamera.',
                        style: TextStyle(color: Color(0xFFE0F2FE), height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Text(
              'Kategori aktivitas',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 10),
            for (final (index, entry) in activities.entries.indexed)
              Card(
                clipBehavior: Clip.antiAlias,
                margin: const EdgeInsets.only(bottom: 10),
                child: ExpansionTile(
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: brandSky,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icons[index], color: brandBlue),
                  ),
                  tilePadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  title: Text(entry.key),
                  children: [
                    for (final activity in entry.value.split('|'))
                      ListTile(
                        contentPadding: const EdgeInsetsDirectional.only(
                          start: 24,
                          end: 16,
                        ),
                        title: Text(activity),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => prepare(context, entry.key, activity),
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

class _CaptureBrief extends StatefulWidget {
  const _CaptureBrief({required this.task});
  final Map<String, dynamic> task;

  @override
  State<_CaptureBrief> createState() => _CaptureBriefState();
}

class _CaptureBriefState extends State<_CaptureBrief> {
  late Future<Map<String, dynamic>?> check = readImu();

  Future<Map<String, dynamic>?> readImu() =>
      clipChannel.invokeMapMethod<String, dynamic>('imuStatus');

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
