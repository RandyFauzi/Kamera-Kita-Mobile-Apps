import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api_client.dart';
import 'auth_screen.dart';
import 'capture_theme.dart';
import 'recording.dart';
import 'task_metadata.dart';
import 'narration.dart';
import 'upload_queue.dart';

const clipChannel = MethodChannel('kamerakita.ai/camera_sensor');
const reviewItems = {
  'head_mount': 'Sudut pandang orang pertama dari kamera kepala',
  'framing': 'Tangan dan area kerja terlihat sepanjang tugas',
  'complete': 'Satu tugas utuh dari awal sampai akhir tanpa potongan tindakan',
  'privacy': 'Gambar dan audio bebas data pribadi',
};

Map<String, bool> technicalChecks(Map specs) {
  final w = specs['width'] as int? ?? 0, h = specs['height'] as int? ?? 0;
  final ms = specs['duration_ms'] as int? ?? 0;
  return {
    'Kontainer MP4': specs['container'] == 'video/mp4',
    'Resolusi minimal Full HD': min(w, h) >= 1080 && max(w, h) >= 1920,
    'Durasi 1–20 menit': ms >= 60000 && ms <= 1200000,
    '30 atau 60 FPS konstan': specs['cfr'] == true,
  };
}

Future<Map<String, int>> inspectImu(File csv) =>
    Isolate.run(() => _countSamples(csv));

Future<Map<String, int>> _countSamples(File csv) async {
  final counts = {'ACCEL': 0, 'GYRO': 0};
  final last = <String, int>{};
  if (!await csv.exists()) return counts;
  var header = true;
  await for (final line
      in csv
          .openRead()
          .transform(utf8.decoder)
          .transform(const LineSplitter())) {
    if (header) {
      if (line.trim() != 'timestamp,sensor,x,y,z') return {};
      header = false;
      continue;
    }
    final fields = line.split(',');
    if (fields.length != 5 || !counts.containsKey(fields[1])) return {};
    final ts = int.tryParse(fields.first);
    final sensor = fields[1];
    if (ts == null ||
        ts <= (last[sensor] ?? 0) ||
        fields.skip(2).any((v) => double.tryParse(v)?.isFinite != true))
      return {};
    last[sensor] = ts;
    counts[sensor] = counts[sensor]! + 1;
  }
  return counts;
}

class ClipReview extends StatefulWidget {
  const ClipReview({
    super.key,
    required this.id,
    required this.directory,
    this.justRecorded = false,
  });
  final String id, directory;
  final bool justRecorded;
  @override
  State<ClipReview> createState() => _ClipReviewState();
}

class _ClipReviewState extends State<ClipReview> {
  Map<String, dynamic> metadata = {}, review = {}, specs = {}, manifest = {};
  Map<String, dynamic> narrations = {};
  String? version;
  Map get selected => narrations[version] ?? {};
  Map get outputSpecs => version == null ? specs : selected['specs'] as Map;
  Map get voiceReview => selected['review'] ?? {};
  Map<String, int> imuCounts = {};
  List<File> consent = [];
  bool uploading = false;
  String? inspectionError;
  late final Future<void> loaded = load();
  File file(String name) => File('${widget.directory}/$name');
  Future<Map<String, dynamic>> read(String name) async =>
      await file(name).exists()
      ? Map<String, dynamic>.from(jsonDecode(await file(name).readAsString()))
      : {};
  Future<void> save(String name, Map value) async {
    final tmp = file('$name.tmp');
    await tmp.writeAsString(jsonEncode(value), flush: true);
    await tmp.rename(file(name).path);
  }

  Future<void> load() async {
    Future<Map<String, int>> loadImu() async {
      final plainImu = file('imu.csv');
      if (await plainImu.exists()) {
        return inspectImu(plainImu).catchError((Object _) => <String, int>{});
      }
      return (await clipChannel
              .invokeMapMethod<String, int>('inspectImu', {'id': widget.id})
              .catchError((Object _) => null)) ??
          <String, int>{};
    }

    Future<void> loadSpecs() async {
      try {
        specs = Map<String, dynamic>.from(
          (await clipChannel.invokeMapMethod<String, dynamic>('inspect', {
            'id': widget.id,
          }))!,
        );
      } catch (e) {
        inspectionError = e.toString();
      }
    }

    final results = await Future.wait<dynamic>([
      loadImu(),
      read('metadata.json'),
      read('review.json'),
      read('narrations.json'),
      read('manifest.json'),
      listConsent(),
      loadSpecs(),
    ]);
    imuCounts = results[0] as Map<String, int>;
    metadata = results[1] as Map<String, dynamic>;
    review = results[2] as Map<String, dynamic>;
    final saved = results[3] as Map<String, dynamic>;
    manifest = results[4] as Map<String, dynamic>;
    narrations = Map<String, dynamic>.from(saved['versions'] ?? {});
    version = saved['active'];
  }

  Future<void> listConsent() async {
    final dir = Directory('${widget.directory}/consent');
    consent = await dir.exists()
        ? await dir
              .list()
              .where((f) => f is File && !f.path.endsWith('.part'))
              .cast<File>()
              .toList()
        : [];
    consent.sort((a, b) => a.path.compareTo(b.path));
  }

  Future<void> selectVersion(String? id, Map<String, dynamic> versions) async {
    await save('narrations.json', {'versions': versions, 'active': id});
    narrations = versions;
    version = id;
  }

  Future<void> importNarration() async {
    final result = await clipChannel.invokeMapMethod<String, dynamic>(
      'importNarration',
      {'id': widget.id},
    );
    if (result == null) return;
    final id = result['version'] as String;
    await selectVersion(id, {
      ...narrations,
      id: {
        'specs': Map<String, dynamic>.from(result['specs'] as Map),
        'review': {},
        'date': DateTime.now().toLocal().toString().split('.').first,
      },
    });
  }

  Future<void> reviewNarration() async {
    final updated = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => NarrationForm(
          initial: voiceReview,
          durationMs: outputSpecs['duration_ms'] ?? 0,
        ),
      ),
    );
    if (updated != null) {
      await selectVersion(version, {
        ...narrations,
        version!: {...selected, 'review': updated},
      });
    }
  }

  String get status {
    if ((imuCounts['ACCEL'] ?? 0) == 0 || (imuCounts['GYRO'] ?? 0) == 0)
      return 'Perlu pemeriksaan IMU';
    if (inspectionError != null || metadata.isEmpty) return 'Perlu data';
    if (technicalChecks(outputSpecs).containsValue(false) ||
        reviewItems.keys.any((k) => review[k] == 'fail')) {
      return 'Perlu perbaikan';
    }
    if (version != null) {
      final checks = narrationChecks(
        voiceReview,
        outputSpecs['duration_ms'] ?? 0,
      );
      if (checks.containsValue(false)) return 'Narasi perlu perbaikan';
      if (checks.containsValue(null)) return 'Narasi belum selesai diperiksa';
    }
    if (!reviewItems.keys.every((k) => review[k] == 'pass') ||
        review['other_people'] == null) {
      return 'Menunggu pemeriksaan manual';
    }
    if (review['other_people'] == true &&
        (consent.isEmpty || review['consent_verified'] != true)) {
      return 'Perlu verifikasi persetujuan';
    }
    return 'Lolos pemeriksaan lokal';
  }

  Future<void> perform(Future<void> Function() action) async {
    if (uploading) return;
    setState(() => uploading = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Gagal: $e')));
      }
    } finally {
      if (mounted) setState(() => uploading = false);
    }
  }

  Future<void> update(String key, dynamic value) async {
    final next = {...review, key: value};
    if (key == 'other_people') next.remove('consent_verified');
    await save('review.json', next);
    review = next;
  }

  Future<void> send() async {
    final client = await ArchiveSession.connect(context);
    if (client == null) return;
    final ok = await UploadQueueManager.instance.uploadClip(
      clipId: widget.id,
      directory: widget.directory,
      client: client,
      metadata: metadata,
      review: review,
      specs: outputSpecs.cast<String, dynamic>(),
      narrationVersion: version,
      voiceReview: voiceReview.cast<String, dynamic>(),
      consentFiles: consent,
      localResult: status,
    );
    if (ok) {
      review = {...review, 'uploaded': true};
      historyRevision.value++;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tersimpan di arsip privat. Menunggu review server.'),
          ),
        );
      }
    } else if (mounted) {
      final err = UploadQueueManager.instance.stateFor(widget.id).errorMessage;
      if (err != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err)),
        );
      }
    }
  }

  Widget _sectionCard({required Widget child}) => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: brandLine.withValues(alpha: 0.85)),
      boxShadow: [
        BoxShadow(
          color: brandInk.withValues(alpha: 0.04),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );

  Widget _choicePill({
    required String label,
    required bool selected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: selected ? activeColor.withValues(alpha: 0.12) : brandSurfaceSoft,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected ? activeColor : brandLine,
                width: selected ? 1.5 : 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: selected ? activeColor : brandMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTelemetryQualityCard() {
    final quality = manifest['quality'] is Map
        ? Map<String, dynamic>.from(manifest['quality'] as Map)
        : const <String, dynamic>{};
    final sync = manifest['sync'] is Map
        ? Map<String, dynamic>.from(manifest['sync'] as Map)
        : const <String, dynamic>{};
    final camera = manifest['camera'] is Map
        ? Map<String, dynamic>.from(manifest['camera'] as Map)
        : const <String, dynamic>{};
    if (quality.isEmpty && sync.isEmpty && camera.isEmpty) {
      return const SizedBox.shrink();
    }

    final handRatio = (quality['hand_in_frame_ratio'] as num?)?.toDouble();
    final handPct = handRatio != null ? (handRatio * 100).round() : null;
    final lowHands = handRatio != null &&
        ((quality['hand_frames_analyzed'] as num?)?.toInt() ?? 0) > 0 &&
        handRatio < 0.30;
    final faceDetected = quality['face_pii_detected'] == true;
    final faceFrames = (quality['face_frames_detected'] as num?)?.toInt() ?? 0;
    final blurMean = (quality['blur_score_mean'] as num?)?.toDouble();
    final lowSharpness = blurMean != null && blurMean > 0 && blurMean < 40.0;
    final offsetMs = (sync['start_offset_ms'] as num?)?.toDouble();
    final mount = camera['mount']?.toString();
    final lens = camera['lens']?.toString();

    return _sectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.analytics_outlined, size: 19, color: brandBlue),
              SizedBox(width: 8),
              Text(
                'Kualitas & Telemetry AI',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: brandInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (handPct != null)
                _telemetryChip(
                  label: 'Tangan di bingkai: $handPct%',
                  color: lowHands
                      ? const Color(0xFFB45309)
                      : const Color(0xFF15803D),
                  bg: lowHands
                      ? const Color(0xFFFEF3C7)
                      : const Color(0xFFDCFCE7),
                ),
              if (blurMean != null && blurMean > 0)
                _telemetryChip(
                  label: 'Ketajaman: ${blurMean.toStringAsFixed(0)}',
                  color: lowSharpness
                      ? const Color(0xFFB45309)
                      : const Color(0xFF0369A1),
                  bg: lowSharpness
                      ? const Color(0xFFFEF3C7)
                      : const Color(0xFFE0F2FE),
                ),
              _telemetryChip(
                label: faceDetected
                    ? 'Wajah terdeteksi ($faceFrames frame)'
                    : 'Privasi wajah aman',
                color: faceDetected
                    ? const Color(0xFFB91C1C)
                    : const Color(0xFF15803D),
                bg: faceDetected
                    ? const Color(0xFFFEE2E2)
                    : const Color(0xFFDCFCE7),
              ),
              if (offsetMs != null)
                _telemetryChip(
                  label: 'Sync IMU: ${offsetMs.toStringAsFixed(1)} ms',
                  color: brandInk,
                  bg: brandSurfaceSoft,
                ),
              if (mount != null || lens != null)
                _telemetryChip(
                  label: [
                    if (mount != null) mount,
                    if (lens != null) lens,
                  ].join(' · '),
                  color: brandInk,
                  bg: brandSurfaceSoft,
                ),
            ],
          ),
          if (lowHands) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: const Text(
                'Peringatan QC: Tangan terlihat kurang dari 30% durasi rekaman. Pertimbangkan merekam ulang agar tidak ditolak.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF92400E),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (faceDetected) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: const Text(
                'Privasi PII: Terdeteksi wajah dalam rekaman. Pastikan persetujuan (consent) tersedia atau rekam ulang tanpa wajah.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF991B1B),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _telemetryChip({
    required String label,
    required Color color,
    required Color bg,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(999),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final qcPass = status == 'Lolos pemeriksaan lokal';
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(widget.justRecorded ? 'Hasil rekaman' : 'Detail rekaman'),
        bottom: uploading
            ? PreferredSize(
                preferredSize: const Size.fromHeight(3),
                child: ValueListenableBuilder<Map<String, ClipUploadState>>(
                  valueListenable: UploadQueueManager.instance.statesNotifier,
                  builder: (_, states, _) => LinearProgressIndicator(
                    value: states[widget.id]?.progress,
                  ),
                ),
              )
            : null,
      ),
      body: FutureBuilder(
        future: loaded,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('Gagal membaca klip: ${snapshot.error}'),
              ),
            );
          }
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 14),
                    Text(
                      'Memeriksa spesifikasi video & sensor…',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: brandMuted,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          final canUpload =
              metadata.isNotEmpty && outputSpecs['duration_ms'] != null;

          return Column(
            children: [
              Expanded(
                child: AbsorbPointer(
                  absorbing: uploading,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        children: [
                          // 1. Hero Task & QC Status Card
                          _sectionCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        metadata['task_name'] ?? 'Rekaman lama',
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineSmall
                                            ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                              color: brandInk,
                                            ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: qcPass
                                            ? const Color(0xFFDCFCE7)
                                            : const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        status,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: qcPass
                                              ? const Color(0xFF15803D)
                                              : const Color(0xFFB45309),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    for (final key in [
                                      'category',
                                      'country',
                                      'workplace_type',
                                      'recorder_role',
                                      'device',
                                    ])
                                      if (metadata[key] != null &&
                                          metadata[key] != '')
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: brandSurfaceSoft,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                            border: Border.all(color: brandLine),
                                          ),
                                          child: Text(
                                            metadata[key].toString(),
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: brandInk,
                                            ),
                                          ),
                                        ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        onPressed: () => perform(
                                          () => clipChannel.invokeMethod<void>(
                                            'play',
                                            {'id': widget.id},
                                          ),
                                        ),
                                        icon: const Icon(Icons.play_arrow_rounded),
                                        label: const Text('Putar video asli'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton(
                                      onPressed: () => perform(() async {
                                        final edited = await Navigator.push<
                                            Map<String, dynamic>>(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                TaskForm(initial: metadata),
                                          ),
                                        );
                                        if (edited != null) {
                                          edited['device'] ??= await clipChannel
                                              .invokeMethod<String>('device');
                                          await save('metadata.json', edited);
                                          metadata = edited;
                                        }
                                      }),
                                      child: const Text('Ubah metadata'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          _buildTelemetryQualityCard(),

                          // 2. IMU & Technical Specs Card
                          _sectionCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Spesifikasi Teknis & IMU',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: brandInk,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: brandSky,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.sensors_rounded,
                                        color: brandBlue,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Text(
                                          'Akselerometer: ${imuCounts['ACCEL'] ?? 0} sampel · Giroskop: ${imuCounts['GYRO'] ?? 0} sampel',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            color: brandInk,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                if (inspectionError != null)
                                  Text(
                                    'Tidak dapat membaca video: $inspectionError',
                                    style: TextStyle(
                                      color: Theme.of(context).colorScheme.error,
                                    ),
                                  )
                                else ...[
                                  Text(
                                    '${outputSpecs['width']} × ${outputSpecs['height']} · ${((outputSpecs['duration_ms'] ?? 0) / 1000).toStringAsFixed(1)} detik · ${outputSpecs['fps']?.toStringAsFixed(2) ?? "?"} FPS · ${outputSpecs['frames']} frame',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: brandMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  for (final item
                                      in technicalChecks(outputSpecs).entries)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        children: [
                                          Icon(
                                            item.value
                                                ? Icons.check_circle_rounded
                                                : Icons.error_outline_rounded,
                                            size: 20,
                                            color: item.value
                                                ? const Color(0xFF15803D)
                                                : const Color(0xFFD97706),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              item.key,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w500,
                                                color: brandInk,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            item.value ? 'Lulus' : 'Periksa',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              color: item.value
                                                  ? const Color(0xFF15803D)
                                                  : const Color(0xFFD97706),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),

                          // 3. Narration Card
                          _sectionCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    const Expanded(
                                      child: Text(
                                        'Narasi (Opsional)',
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w800,
                                          color: brandInk,
                                        ),
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: () => perform(importNarration),
                                      icon: const Icon(
                                        Icons.video_file_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Impor MP4 bernarasi'),
                                    ),
                                  ],
                                ),
                                if (narrations.isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  DropdownButtonFormField<String>(
                                    initialValue: version ?? 'original',
                                    key: ValueKey(version),
                                    decoration: const InputDecoration(
                                      labelText:
                                          'Versi untuk diperiksa dan diarsipkan',
                                    ),
                                    items: [
                                      const DropdownMenuItem(
                                        value: 'original',
                                        child: Text('Video asli'),
                                      ),
                                      for (final item in narrations.entries)
                                        DropdownMenuItem(
                                          value: item.key,
                                          child: Text(
                                            'Narasi ${item.value['date']}',
                                          ),
                                        ),
                                    ],
                                    onChanged: (v) => perform(
                                      () => selectVersion(
                                        v == 'original' ? null : v,
                                        narrations,
                                      ),
                                    ),
                                  ),
                                  if (version != null) ...[
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: FilledButton.icon(
                                            onPressed: () => perform(
                                              () => clipChannel
                                                  .invokeMethod<void>('play', {
                                                    'id': widget.id,
                                                    'version': version,
                                                  }),
                                            ),
                                            icon: const Icon(Icons.play_arrow),
                                            label: const Text(
                                              'Putar video bernarasi',
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton(
                                          onPressed: () =>
                                              perform(reviewNarration),
                                          child: const Text('Periksa narasi'),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Trek audio: ${outputSpecs['audio_tracks']} · Durasi asli: ${((specs['duration_ms'] ?? 0) / 1000).toStringAsFixed(2)} detik',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: brandMuted,
                                      ),
                                    ),
                                    if (voiceReview['words'] != null &&
                                        (outputSpecs['duration_ms'] ?? 0) > 0)
                                      Text(
                                        '${(voiceReview['words'] * 60000 / outputSpecs['duration_ms']).toStringAsFixed(1)} kata/menit',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    for (final e in narrationChecks(
                                      voiceReview,
                                      outputSpecs['duration_ms'] ?? 0,
                                    ).entries)
                                      Text(
                                        '${e.value == null
                                            ? "Belum diperiksa"
                                            : e.value == true
                                                ? "Lulus"
                                                : "Perlu perbaikan"} · ${e.key}',
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                  ],
                                ],
                              ],
                            ),
                          ),

                          // 4. Review Isi Klip Card (Readable Choice Pills, No Truncation!)
                          _sectionCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Review Isi Klip',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: brandInk,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                for (final item in reviewItems.entries) ...[
                                  Text(
                                    item.value,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: brandInk,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      _choicePill(
                                        label: 'Sesuai',
                                        selected: review[item.key] == 'pass',
                                        activeColor: const Color(0xFF15803D),
                                        onTap: () =>
                                            perform(() => update(item.key, 'pass')),
                                      ),
                                      const SizedBox(width: 8),
                                      _choicePill(
                                        label: 'Perlu perbaikan',
                                        selected: review[item.key] == 'fail',
                                        activeColor: const Color(0xFFB91C1C),
                                        onTap: () =>
                                            perform(() => update(item.key, 'fail')),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 14),
                                ],
                                const Text(
                                  'Apakah ada orang lain terlihat di video?',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: brandInk,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    _choicePill(
                                      label: 'Tidak',
                                      selected: review['other_people'] == false,
                                      activeColor: brandBlue,
                                      onTap: () => perform(
                                        () => update('other_people', false),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _choicePill(
                                      label: 'Ya',
                                      selected: review['other_people'] == true,
                                      activeColor: const Color(0xFFD97706),
                                      onTap: () => perform(
                                        () => update('other_people', true),
                                      ),
                                    ),
                                  ],
                                ),
                                if (review['other_people'] == true) ...[
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    icon: const Icon(Icons.attach_file),
                                    label: Text(
                                      'Lampirkan consent (${consent.length} berkas)',
                                    ),
                                    onPressed: () => perform(() async {
                                      if (await clipChannel.invokeMethod<bool>(
                                            'consent',
                                            {'id': widget.id},
                                          ) ==
                                          true) {
                                        await listConsent();
                                        await update('consent_verified', false);
                                      }
                                    }),
                                  ),
                                  CheckboxListTile(
                                    contentPadding: EdgeInsets.zero,
                                    value: review['consent_verified'] == true,
                                    title: const Text(
                                      'Formulir bertanda tangan saat sesi tersedia untuk setiap orang lain yang terlihat',
                                      style: TextStyle(fontSize: 13.5),
                                    ),
                                    onChanged: consent.isEmpty
                                        ? null
                                        : (v) => perform(
                                            () => update('consent_verified', v),
                                          ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // 5. Sticky SafeArea Bottom Action Bar (Never overlapped by Android nav bar!)
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(color: brandLine.withValues(alpha: 0.9)),
                    ),
                  ),
                  child: Center(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ValueListenableBuilder<Map<String, ClipUploadState>>(
                            valueListenable:
                                UploadQueueManager.instance.statesNotifier,
                            builder: (_, states, _) {
                              final up = states[widget.id];
                              if (!uploading &&
                                  up?.phase != ClipUploadPhase.failed) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    if (uploading)
                                      ClipRRect(
                                        borderRadius:
                                            BorderRadius.circular(999),
                                        child: LinearProgressIndicator(
                                          value: up?.progress,
                                          minHeight: 6,
                                        ),
                                      ),
                                    if (up?.statusText != null) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        up!.statusText!,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: brandBlue,
                                        ),
                                      ),
                                    ],
                                    if (up?.phase == ClipUploadPhase.failed &&
                                        up?.errorMessage != null) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        up!.errorMessage!,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: Theme.of(
                                            context,
                                          ).colorScheme.error,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                          FilledButton.icon(
                            onPressed: (!canUpload || uploading)
                                ? null
                                : () => perform(send),
                            icon: const Icon(Icons.cloud_upload_rounded),
                            label: Text(
                              uploading
                                  ? 'Mengunggah…'
                                  : 'Simpan versi ke arsip server',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class ArchiveSession {
  static Future<Dio?> connect(BuildContext context) async {
    if (ApiClient.instance.isAuthenticated) return ApiClient.instance.dio;
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
    if (ok != true || !ApiClient.instance.isAuthenticated) return null;
    return ApiClient.instance.dio;
  }
}
