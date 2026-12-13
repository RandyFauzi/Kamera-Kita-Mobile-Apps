import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'task_metadata.dart';

class TaskDefinition {
  const TaskDefinition({
    required this.id,
    required this.taskName,
    required this.category,
    required this.estimatedMinutes,
    required this.maxDurationMinutes,
    required this.teamName,
    required this.steps,
    required this.donts,
    this.domain,
    this.description,
    this.videoPreviewUrl,
  });

  final String id;
  final String taskName;
  final String category;
  final int estimatedMinutes;
  final int maxDurationMinutes;
  final String teamName;
  final List<String> steps;
  final List<String> donts;
  final String? domain;
  final String? description;
  final String? videoPreviewUrl;

  factory TaskDefinition.fromJson(Map<String, dynamic> json) {
    final stepsRaw = json['steps'];
    final dontsRaw = json['donts'];
    return TaskDefinition(
      id: (json['id'] ?? json['task_name'] ?? '').toString(),
      taskName: (json['task_name'] ?? 'Tugas').toString(),
      category: (json['category'] ?? 'Repairs and DIY').toString(),
      estimatedMinutes: (json['estimated_minutes'] as num?)?.toInt() ?? 10,
      maxDurationMinutes:
          (json['max_duration_minutes'] as num?)?.toInt() ?? 20,
      teamName: (json['team_name'] ?? 'Pilot 1618 · KameraKita AI').toString(),
      domain: json['domain']?.toString(),
      description: json['description']?.toString(),
      videoPreviewUrl: json['video_preview_url'] as String?,
      steps: stepsRaw is List
          ? stepsRaw.map((e) => e.toString()).toList()
          : const ['Siapkan alat dan area kerja', 'Lakukan tugas secara utuh'],
      donts: dontsRaw is List
          ? dontsRaw.map((e) => e.toString()).toList()
          : const ['Jangan menutup area tangan dari bingkai kamera'],
    );
  }
}

class TaskCatalogRepository {
  static List<TaskDefinition>? _cached;
  static DateTime? _cachedAt;
  static bool lastFetchFromServer = false;
  static const Duration _cacheTtl = Duration(seconds: 30);

  static const _defaultGuides = <String, (int, List<String>, List<String>)>{
    'Woodworking': (
      10,
      [
        'Siapkan kayu, alat ukur, dan perkakas di meja kerja',
        'Lakukan pengukuran, pemotongan, atau penghalusan secara berurutan',
        'Periksa hasil akhir dan rapikan area kerja sebelum berhenti',
      ],
      [
        'Jangan memotong atau mengampelas di luar jangkauan kamera',
        'Jangan meninggalkan alat tajam menutupi objek utama',
      ],
    ),
    'Home repair': (
      12,
      [
        'Siapkan peralatan perbaikan yang dibutuhkan di area kerja',
        'Kerjakan perbaikan langkah demi langkah dengan kedua tangan terlihat',
        'Uji fungsi hasil perbaikan di akhir rekaman',
      ],
      [
        'Jangan menampakkan data pribadi atau alamat rumah di kamera',
        'Jangan menjeda proses di tengah langkah perbaikan',
      ],
    ),
    'Sewing': (
      15,
      [
        'Siapkan kain, benang, dan jarum atau mesin jahit di meja',
        'Jahit mengikuti pola dengan gerakan tangan yang stabil',
        'Tunjukkan hasil jahitan selama 2–3 detik sebelum selesai',
      ],
      [
        'Jangan menutupi area jahitan dengan lengan atau kepala',
        'Jangan mengganti proyek di tengah sesi rekaman',
      ],
    ),
    'Automotive repair and maintenance': (
      20,
      [
        'Siapkan kunci dan komponen kendaraan di area yang cukup cahaya',
        'Lakukan pemeriksaan atau pemasangan komponen secara utuh',
        'Pastikan hasil pemasangan terlihat jelas sebelum mengakhiri klip',
      ],
      [
        'Jangan merekam pelat nomor atau dokumen kendaraan pribadi',
        'Jangan bergerak terlalu cepat hingga gambar buram',
      ],
    ),
    'Drawing and painting': (
      12,
      [
        'Siapkan kertas atau kanvas beserta alat gambar di permukaan datar',
        'Buat sketsa hingga pewarnaan secara berkesinambungan',
        'Tahan tampilan akhir karya selama 2–3 detik sebelum stop',
      ],
      [
        'Jangan memiringkan kamera ke arah wajah orang lain',
        'Jangan memotong atau mengedit bagian tengah proses',
      ],
    ),
    'Soldering and microsoldering': (
      15,
      [
        'Siapkan papan sirkuit, solder, timah, dan pencahayaan yang terang',
        'Lakukan penyolderan komponen dengan kedua tangan terlihat jelas',
        'Periksa sambungan akhir dengan posisi kamera stabil',
      ],
      [
        'Jangan membiarkan asap solder menghalangi fokus lensa',
        'Jangan melepas kamera kepala sebelum rekaman dihentikan',
      ],
    ),
    'Barista workflows': (
      10,
      [
        'Siapkan biji kopi, portafilter, dan cangkir di area bar',
        'Lakukan penggilingan, tamping, ekstraksi, hingga penyajian utuh',
        'Tunjukkan hasil minuman di meja saji selama 2–3 detik',
      ],
      [
        'Jangan merekam wajah pelanggan atau struk pembayaran',
        'Jangan meninggalkan area kamera saat proses berlangsung',
      ],
    ),
  };

  static void invalidateCache() {
    _cached = null;
    _cachedAt = null;
  }

  /// Fetches tasks dynamically from the shared dashboard database API.
  /// Falls back to structured catalog defaults when offline or in tests.
  static Future<List<TaskDefinition>> fetchTasks({
    bool forceRefresh = false,
    String? languageCode,
    Dio? client,
  }) async {
    final cacheValid =
        !forceRefresh &&
        _cached != null &&
        _cachedAt != null &&
        DateTime.now().difference(_cachedAt!) < _cacheTtl;
    if (cacheValid) return _cached!;

    if (!kIsWeb || client != null) {
      try {
        final dio = client ?? ApiClient.instance.dio;
        final res = await dio.get<dynamic>(
          '/mobile/skilled-trade/tasks',
          queryParameters: languageCode != null ? {'lang': languageCode} : null,
          options: languageCode != null
              ? Options(headers: {'Accept-Language': languageCode})
              : null,
        );
        final list = res.data is Map ? (res.data as Map)['data'] : res.data;
        if (list is List && list.isNotEmpty) {
          _cached = list
              .whereType<Map>()
              .map((e) => TaskDefinition.fromJson(Map<String, dynamic>.from(e)))
              .toList();
          _cachedAt = DateTime.now();
          lastFetchFromServer = true;
          return _cached!;
        }
      } catch (_) {
        // Offline or local test environment: fall back cleanly below.
      }
    }

    lastFetchFromServer = false;
    _cached = fallbackCatalog();
    _cachedAt = null;
    return _cached!;
  }

  static List<TaskDefinition> fallbackCatalog() {
    final result = <TaskDefinition>[];
    for (final entry in activities.entries) {
      for (final activity in entry.value.split('|')) {
        final guide = _defaultGuides[activity];
        result.add(
          TaskDefinition(
            id: '${entry.key}::$activity',
            taskName: activity,
            category: entry.key,
            estimatedMinutes: guide?.$1 ?? 10,
            maxDurationMinutes: 20,
            teamName: 'Pilot 1618 · KameraKita AI',
            steps: guide?.$2 ??
                [
                  'Siapkan peralatan dan bahan untuk $activity di area kerja',
                  'Lakukan seluruh langkah $activity secara berurutan dengan kedua tangan terlihat',
                  'Tahan tampilan hasil akhir selama 2–3 detik sebelum menghentikan rekaman',
                ],
            donts: guide?.$3 ??
                [
                  'Jangan membiarkan wajah atau data pribadi terekam kamera',
                  'Jangan menghentikan atau mengganti tugas di tengah rekaman',
                ],
          ),
        );
      }
    }
    return result;
  }
}
