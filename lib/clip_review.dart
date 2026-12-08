import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'task_metadata.dart';
import 'narration.dart';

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
  Map<String, dynamic> metadata = {}, review = {}, specs = {};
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
    imuCounts = await inspectImu(file('imu.csv'))
        .catchError((Object _) => <String, int>{});
    metadata = await read('metadata.json');
    review = await read('review.json');
    final saved = await read('narrations.json');
    narrations = Map<String, dynamic>.from(saved['versions'] ?? {});
    version = saved['active'];
    await listConsent();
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
    final specs = outputSpecs;
    final fields = <String, dynamic>{
      'clip_id': widget.id,
      'metadata': jsonEncode({
        for (final key in [
          'task_name',
          'category',
          'country',
          'workplace_type',
          'device',
          'recorder_role',
        ])
          key: metadata[key],
        'narrated': version != null,
        'resolution': '${specs['width']}x${specs['height']}',
        'fps': specs['fps'],
        'duration': (specs['duration_ms'] as num) / 1000,
      }),
      'inspection': jsonEncode({...specs, 'checks': technicalChecks(specs)}),
      'review': jsonEncode({
        ...review,
        if (version != null)
          'narration': {
            'review': voiceReview,
            'checks': narrationChecks(voiceReview, specs['duration_ms'] ?? 0),
          },
        'local_result': status,
        'country_code': metadata['country_code'],
        'region': metadata['region'],
      }),
      if (version != null)
        'narration_video': await MultipartFile.fromFile(
          file('narration/$version.mp4').path,
          contentType: DioMediaType('video', 'mp4'),
        ),
      'video': await MultipartFile.fromFile(
        file('video.mp4').path,
        contentType: DioMediaType('video', 'mp4'),
      ),
      if (await file('imu.csv').exists())
        'sensor': await MultipartFile.fromFile(file('imu.csv').path),
      if (await file('manifest.json').exists())
        'manifest': await MultipartFile.fromFile(file('manifest.json').path),
      if (review['other_people'] == true)
        'consent[]': [
          for (final f in consent) await MultipartFile.fromFile(f.path),
        ],
    };
    try {
      final response = await client.post(
        version == null
            ? '/mobile/skilled-trade/clips'
            : '/mobile/skilled-trade/clips/narrated',
        data: FormData.fromMap(fields),
      );
      if (response.data is! Map ||
          response.data['clip_id'] != widget.id ||
          (version != null && response.data['narration_sha256'] == null)) {
        throw StateError('Respons arsip tidak sesuai');
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tersimpan di arsip privat. Menunggu review server.'),
          ),
        );
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) ArchiveSession.clear();
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.justRecorded ? 'Hasil rekaman' : 'Detail rekaman'),
      bottom: uploading
          ? const PreferredSize(
              preferredSize: Size.fromHeight(3),
              child: LinearProgressIndicator(),
            )
          : null,
    ),
    body: FutureBuilder(
      future: loaded,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Gagal membaca klip: ${snapshot.error}'));
        }
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        return AbsorbPointer(
          absorbing: uploading,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (widget.justRecorded)
                const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.check_circle_outline),
                  title: Text('Rekaman tersimpan di perangkat'),
                  subtitle: Text(
                    'Putar klip dan tinjau QC sebelum mengarsipkan.',
                  ),
                ),
              Text(
                metadata['task_name'] ?? 'Rekaman lama',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.sensors),
                  title: const Text('IMU rekaman asli'),
                  subtitle: Text(
                    'Akselerometer: ${imuCounts['ACCEL'] ?? 0} sampel · Giroskop: ${imuCounts['GYRO'] ?? 0} sampel',
                  ),
                ),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  status == 'Lolos pemeriksaan lokal'
                      ? Icons.verified_outlined
                      : Icons.fact_check_outlined,
                ),
                title: const Text('Status QC'),
                subtitle: Text(status),
              ),
              FilledButton.icon(
                onPressed: () => perform(
                  () =>
                      clipChannel.invokeMethod<void>('play', {'id': widget.id}),
                ),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Putar video asli'),
              ),
              for (final row in [
                ('Kategori', 'category'),
                ('Negara', 'country'),
                ('Wilayah', 'region'),
                ('Tempat kerja', 'workplace_type'),
                ('Peran', 'recorder_role'),
                ('Perangkat', 'device'),
              ])
                if (metadata[row.$2] != null && metadata[row.$2] != '')
                  Text('${row.$1}: ${metadata[row.$2]}'),
              OutlinedButton.icon(
                onPressed: () => perform(importNarration),
                icon: const Icon(Icons.video_file_outlined),
                label: const Text('Impor MP4 bernarasi'),
              ),
              if (narrations.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: version ?? 'original',
                  key: ValueKey(version),
                  decoration: const InputDecoration(
                    labelText: 'Versi untuk diperiksa dan diarsipkan',
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: 'original',
                      child: Text('Video asli'),
                    ),
                    for (final item in narrations.entries)
                      DropdownMenuItem(
                        value: item.key,
                        child: Text('Narasi ${item.value['date']}'),
                      ),
                  ],
                  onChanged: (v) => perform(
                    () => selectVersion(v == 'original' ? null : v, narrations),
                  ),
                ),
                if (version != null) ...[
                  FilledButton.icon(
                    onPressed: () => perform(
                      () => clipChannel.invokeMethod<void>('play', {
                        'id': widget.id,
                        'version': version,
                      }),
                    ),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Putar video bernarasi'),
                  ),
                  Text(
                    'Trek audio: ${outputSpecs['audio_tracks']} · Durasi asli: ${((specs['duration_ms'] ?? 0) / 1000).toStringAsFixed(2)} detik',
                  ),
                  OutlinedButton(
                    onPressed: () => perform(reviewNarration),
                    child: const Text('Periksa narasi'),
                  ),
                  if (voiceReview['words'] != null &&
                      (outputSpecs['duration_ms'] ?? 0) > 0)
                    Text(
                      '${(voiceReview['words'] * 60000 / outputSpecs['duration_ms']).toStringAsFixed(1)} kata/menit',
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
                    ),
                ],
              ],
              TextButton(
                onPressed: () => perform(() async {
                  final edited = await Navigator.push<Map<String, dynamic>>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TaskForm(initial: metadata),
                    ),
                  );
                  if (edited != null) {
                    edited['device'] ??= await clipChannel.invokeMethod<String>(
                      'device',
                    );
                    await save('metadata.json', edited);
                    metadata = edited;
                  }
                }),
                child: const Text('Ubah metadata'),
              ),
              const Divider(),
              Text(
                version == null
                    ? 'Spesifikasi MP4 asli'
                    : 'Spesifikasi MP4 bernarasi',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              if (inspectionError != null)
                Text('Tidak dapat membaca video: $inspectionError')
              else ...[
                Text(
                  'Kontainer: ${outputSpecs['container'] ?? "tidak diketahui"}',
                ),
                Text(
                  '${outputSpecs['width']} × ${outputSpecs['height']} · ${outputSpecs['codec']} · rotasi ${outputSpecs['rotation']}°',
                ),
                Text(
                  '${((outputSpecs['duration_ms'] ?? 0) / 1000).toStringAsFixed(2)} detik · ${outputSpecs['fps']?.toStringAsFixed(3) ?? "?"} FPS · ${outputSpecs['frames']} frame',
                ),
                for (final item in technicalChecks(outputSpecs).entries)
                  ListTile(
                    dense: true,
                    leading: Icon(
                      item.value ? Icons.check_circle : Icons.error_outline,
                    ),
                    title: Text(item.key),
                    trailing: Text(item.value ? 'Lulus' : 'Periksa'),
                  ),
              ],
              const Divider(),
              Text(
                'Review isi klip',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              for (final item in reviewItems.entries)
                DropdownButtonFormField<String>(
                  initialValue: review[item.key],
                  decoration: InputDecoration(labelText: item.value),
                  items: const [
                    DropdownMenuItem(value: 'pass', child: Text('Sesuai')),
                    DropdownMenuItem(
                      value: 'fail',
                      child: Text('Perlu perbaikan'),
                    ),
                  ],
                  onChanged: (v) => perform(() => update(item.key, v)),
                ),
              DropdownButtonFormField<bool>(
                initialValue: review['other_people'],
                decoration: const InputDecoration(
                  labelText: 'Orang lain terlihat?',
                ),
                items: const [
                  DropdownMenuItem(value: false, child: Text('Tidak')),
                  DropdownMenuItem(value: true, child: Text('Ya')),
                ],
                onChanged: (v) => perform(() => update('other_people', v)),
              ),
              if (review['other_people'] == true) ...[
                TextButton.icon(
                  icon: const Icon(Icons.attach_file),
                  label: Text('Lampirkan consent (${consent.length} berkas)'),
                  onPressed: () => perform(() async {
                    if (await clipChannel.invokeMethod<bool>('consent', {
                          'id': widget.id,
                        }) ==
                        true) {
                      await listConsent();
                      await update('consent_verified', false);
                    }
                  }),
                ),
                CheckboxListTile(
                  value: review['consent_verified'] == true,
                  title: const Text(
                    'Formulir bertanda tangan saat sesi tersedia untuk setiap orang lain yang terlihat',
                  ),
                  onChanged: consent.isEmpty
                      ? null
                      : (v) => perform(() => update('consent_verified', v)),
                ),
              ],
              const Divider(),
              FilledButton(
                onPressed:
                    metadata.isEmpty || outputSpecs['duration_ms'] == null
                    ? null
                    : () => perform(send),
                child: const Text('Simpan versi ke arsip server'),
              ),
              if (uploading) const LinearProgressIndicator(),
            ],
          ),
        );
      },
    ),
  );
}

class ArchiveSession {
  static Dio? client;
  static String? role;
  static bool get isAdmin => role?.toLowerCase() == 'admin';

  static void clear() {
    client = null;
    role = null;
  }

  static Future<Dio?> connect(BuildContext context) async {
    if (client != null) return client;
    String email = '', password = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Masuk ke arsip mitra'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
                onChanged: (v) => email = v.trim(),
              ),
              TextField(
                decoration: const InputDecoration(labelText: 'Kata sandi'),
                obscureText: true,
                onChanged: (v) => password = v,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Masuk'),
          ),
        ],
      ),
    );
    if (ok != true) return null;
    const endpoint = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://127.0.0.1:8000/api',
    );
    final uri = Uri.parse(endpoint);
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' &&
            {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host))) {
      throw StateError('Server jarak jauh memerlukan HTTPS');
    }
    final api = Dio(
      BaseOptions(
        baseUrl: endpoint,
        headers: {'Accept': 'application/json'},
        connectTimeout: const Duration(seconds: 20),
        sendTimeout: const Duration(minutes: 15),
        receiveTimeout: const Duration(minutes: 3),
      ),
    );
    final response = await api.post(
      '/mobile/login',
      data: {'email': email, 'password': password},
    );
    final data = response.data;
    final token = data['token'] as String;
    final parsedRole = data is Map
        ? (data['role'] ??
                (data['user'] is Map ? data['user']['role'] : null) ??
                (data['is_admin'] == true ? 'admin' : null))
            ?.toString()
        : null;
    api.options.headers['Authorization'] = 'Bearer $token';
    client = api;
    role = parsedRole;
    return api;
  }
}
