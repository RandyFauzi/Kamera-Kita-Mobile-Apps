import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'capture_theme.dart';

class LegalConsentState {
  const LegalConsentState({
    this.termsAccepted = false,
    this.termsVersion = '1.0',
    this.termsAcceptedAt,
    this.privacyVersion = '1.0',
    this.consentVideoAndImu = false,
    this.consentAudioNarration = false,
    this.consentAiDataset = false,
  });

  final bool termsAccepted;
  final String termsVersion;
  final DateTime? termsAcceptedAt;
  final String privacyVersion;
  final bool consentVideoAndImu;
  final bool consentAudioNarration;
  final bool consentAiDataset;

  int get privacyConsentCount => [
        consentVideoAndImu,
        consentAudioNarration,
        consentAiDataset,
      ].where((v) => v).length;

  bool get allPrivacyConsentsGranted => privacyConsentCount == 3;

  LegalConsentState copyWith({
    bool? termsAccepted,
    String? termsVersion,
    DateTime? termsAcceptedAt,
    String? privacyVersion,
    bool? consentVideoAndImu,
    bool? consentAudioNarration,
    bool? consentAiDataset,
  }) {
    return LegalConsentState(
      termsAccepted: termsAccepted ?? this.termsAccepted,
      termsVersion: termsVersion ?? this.termsVersion,
      termsAcceptedAt: termsAcceptedAt ?? this.termsAcceptedAt,
      privacyVersion: privacyVersion ?? this.privacyVersion,
      consentVideoAndImu: consentVideoAndImu ?? this.consentVideoAndImu,
      consentAudioNarration:
          consentAudioNarration ?? this.consentAudioNarration,
      consentAiDataset: consentAiDataset ?? this.consentAiDataset,
    );
  }

  factory LegalConsentState.fromJson(Map<String, dynamic> json) {
    final rawDate = json['terms_accepted_at']?.toString();
    return LegalConsentState(
      termsAccepted: json['terms_accepted'] == true,
      termsVersion: (json['terms_version'] ?? '1.0').toString(),
      termsAcceptedAt:
          rawDate != null ? DateTime.tryParse(rawDate) : null,
      privacyVersion: (json['privacy_version'] ?? '1.0').toString(),
      consentVideoAndImu: json['consent_video_and_imu'] == true,
      consentAudioNarration: json['consent_audio_narration'] == true,
      consentAiDataset: json['consent_ai_dataset'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'terms_accepted': termsAccepted,
        'terms_version': termsVersion,
        if (termsAcceptedAt != null)
          'terms_accepted_at': termsAcceptedAt!.toUtc().toIso8601String(),
        'privacy_version': privacyVersion,
        'consent_video_and_imu': consentVideoAndImu,
        'consent_audio_narration': consentAudioNarration,
        'consent_ai_dataset': consentAiDataset,
      };
}

final ValueNotifier<LegalConsentState> legalConsentNotifier =
    ValueNotifier<LegalConsentState>(const LegalConsentState());

class LegalRepository {
  static const String _apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api',
  );

  static Future<void> fetchConsentStatus({Dio? client}) async {
    if (kIsWeb && client == null) return;
    try {
      final dio = client ??
          Dio(
            BaseOptions(
              baseUrl: _apiBaseUrl,
              connectTimeout: const Duration(seconds: 3),
              receiveTimeout: const Duration(seconds: 4),
              headers: const {'Accept': 'application/json'},
            ),
          );
      final res = await dio.get<dynamic>('/mobile/preferences/legal');
      final raw = res.data is Map && (res.data as Map)['data'] is Map
          ? (res.data as Map)['data'] as Map
          : res.data;
      if (raw is Map) {
        legalConsentNotifier.value =
            LegalConsentState.fromJson(Map<String, dynamic>.from(raw));
      }
    } catch (_) {
      // Offline or test environment: keep current defaults.
    }
  }

  static Future<void> saveConsentState(
    LegalConsentState next, {
    Dio? client,
  }) async {
    legalConsentNotifier.value = next;
    if (kIsWeb && client == null) return;
    try {
      final dio = client ??
          Dio(
            BaseOptions(
              baseUrl: _apiBaseUrl,
              connectTimeout: const Duration(seconds: 3),
              receiveTimeout: const Duration(seconds: 4),
              headers: const {
                'Accept': 'application/json',
                'Content-Type': 'application/json',
              },
            ),
          );
      await dio.patch<dynamic>(
        '/mobile/preferences/legal',
        data: next.toJson(),
      );
    } catch (_) {
      // Offline or test environment: local state remains updated.
    }
  }
}

class TermsOfUseScreen extends StatefulWidget {
  const TermsOfUseScreen({super.key});

  @override
  State<TermsOfUseScreen> createState() => _TermsOfUseScreenState();
}

class _TermsOfUseScreenState extends State<TermsOfUseScreen> {
  bool _checked = false;

  @override
  void initState() {
    super.initState();
    _checked = legalConsentNotifier.value.termsAccepted;
    LegalRepository.fetchConsentStatus();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ValueListenableBuilder<LegalConsentState>(
              valueListenable: legalConsentNotifier,
              builder: (context, state, _) {
                final accepted = state.termsAccepted;
                return Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                        children: [
                          const _LegalHeader(),
                          const SizedBox(height: 18),
                          const Text(
                            'Ketentuan penggunaan',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: brandInk,
                              letterSpacing: -0.6,
                            ),
                          ),
                          const SizedBox(height: 14),
                          _StatusBanner(
                            title: accepted
                                ? 'Ketentuan telah disetujui.'
                                : 'Belum disetujui.',
                            subtitle: 'Versi saat ini: ${state.termsVersion}',
                            accepted: accepted,
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: brandSurfaceSoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Ketentuan penting: harap baca sebelum menyetujui',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: brandInk,
                                    height: 1.3,
                                  ),
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'Ringkasan ini menyoroti poin utama kontribusi data KameraKita AI (Pilot 1618). Ketentuan penuh tetap berlaku.',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: brandMuted,
                                    height: 1.45,
                                  ),
                                ),
                                SizedBox(height: 14),
                                _BulletSection(
                                  title: 'Hubungan Kemitraan & Kelayakan Usia',
                                  body:
                                      'Anda menyatakan berusia minimal 18 tahun dan berpartisipasi secara langsung sebagai kontributor independen atau melalui mitra resmi KameraKita AI.',
                                ),
                                SizedBox(height: 12),
                                _BulletSection(
                                  title: 'Tidak Ada Jaminan Kuota Tugas',
                                  body:
                                      'Pengambilan tugas bersifat sukarela. KameraKita AI tidak menjanjikan jumlah minimum tugas, jam produksi, pendapatan, maupun akses berkelanjutan.',
                                ),
                                SizedBox(height: 12),
                                _BulletSection(
                                  title: 'Pembayaran Bergantung pada Penerimaan QC',
                                  body:
                                      'Mengunggah video tidak otomatis berarti diterima. Insentif hanya dibayarkan untuk rekaman yang lolos pemeriksaan teknis (1080p landscape, 30/60 FPS konstan, IMU lengkap) dan tinjauan kualitas.',
                                ),
                                SizedBox(height: 12),
                                _BulletSection(
                                  title: 'Pengalihan Hak & Lisensi Dataset AI',
                                  body:
                                      'Untuk setiap materi rekaman yang diterima, Anda mengalihkan hak penggunaan komersial dan non-komersial kepada KameraKita AI guna pelatihan model computer vision, robotika, dan AI.',
                                ),
                                SizedBox(height: 12),
                                _BulletSection(
                                  title: 'Kepatuhan Keamanan & Privasi Lapangan',
                                  body:
                                      'Anda wajib mematuhi SOP keselamatan kerja serta dilarang merekam individu di bawah 18 tahun, wajah tanpa izin, dokumen identitas, pelat nomor, atau informasi rahasia.',
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(top: BorderSide(color: brandLine)),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Material(
                            type: MaterialType.transparency,
                            child: CheckboxListTile(
                              value: _checked,
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              activeColor: brandDeepBlue,
                              title: const Text(
                                'Saya telah membaca dan menyetujui Ketentuan Penggunaan KameraKita AI.',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: brandInk,
                                ),
                              ),
                              onChanged: (v) =>
                                  setState(() => _checked = v ?? false),
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                              onPressed: !_checked
                                  ? null
                                  : () async {
                                      await LegalRepository.saveConsentState(
                                        state.copyWith(
                                          termsAccepted: true,
                                          termsAcceptedAt: DateTime.now(),
                                        ),
                                      );
                                      if (!context.mounted) return;
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Ketentuan penggunaan berhasil disetujui.',
                                          ),
                                        ),
                                      );
                                    },
                              style: FilledButton.styleFrom(
                                backgroundColor: brandDeepBlue,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 15),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                accepted
                                    ? 'Ketentuan Disetujui'
                                    : 'Setujui Ketentuan',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class PrivacyChoicesScreen extends StatefulWidget {
  const PrivacyChoicesScreen({super.key});

  @override
  State<PrivacyChoicesScreen> createState() => _PrivacyChoicesScreenState();
}

class _PrivacyChoicesScreenState extends State<PrivacyChoicesScreen> {
  late bool _videoAndImu;
  late bool _audioNarration;
  late bool _aiDataset;

  @override
  void initState() {
    super.initState();
    final current = legalConsentNotifier.value;
    _videoAndImu = current.consentVideoAndImu;
    _audioNarration = current.consentAudioNarration;
    _aiDataset = current.consentAiDataset;
    LegalRepository.fetchConsentStatus().then((_) {
      if (!mounted) return;
      final updated = legalConsentNotifier.value;
      setState(() {
        _videoAndImu = updated.consentVideoAndImu;
        _audioNarration = updated.consentAudioNarration;
        _aiDataset = updated.consentAiDataset;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ValueListenableBuilder<LegalConsentState>(
              valueListenable: legalConsentNotifier,
              builder: (context, state, _) {
                final allGranted = state.allPrivacyConsentsGranted;
                return Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
                        children: [
                          const _LegalHeader(),
                          const SizedBox(height: 18),
                          const Text(
                            'Pilihan privasi',
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: brandInk,
                              letterSpacing: -0.6,
                            ),
                          ),
                          const SizedBox(height: 14),
                          _StatusBanner(
                            title: allGranted
                                ? 'Semua persetujuan privasi aktif (3/3).'
                                : 'Anda akan ditanya sebelum rekaman pertama.',
                            subtitle:
                                'Versi saat ini: ${state.privacyVersion}',
                            accepted: allGranted,
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: brandSurfaceSoft,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tentang formulir ini',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: brandInk,
                                  ),
                                ),
                                SizedBox(height: 8),
                                Text(
                                  'Anda menerima formulir ini karena akan melakukan tugas perekaman untuk proyek pengumpulan data KameraKita AI. Rekaman digunakan untuk menyusun dataset kecerdasan buatan (AI), machine learning, computer vision, dan robotika.',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: brandMuted,
                                    height: 1.45,
                                  ),
                                ),
                                SizedBox(height: 10),
                                Text(
                                  'Partisipasi bersifat sukarela dan terbatas untuk orang dewasa berusia 18 tahun ke atas. Ketiga persetujuan pada Bagian 2 diperlukan agar KameraKita AI dapat merekam dan memproses data sesi Anda sesuai UU PDP No. 27 Tahun 2022.',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: brandMuted,
                                    height: 1.45,
                                  ),
                                ),
                                SizedBox(height: 14),
                                Text(
                                  'Penanggung jawab & keamanan data',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: brandInk,
                                  ),
                                ),
                                SizedBox(height: 6),
                                Text(
                                  'KameraKita AI (Tim Pengumpulan Data Pilot 1618) · privacy@kamerakita.ai\nData disimpan terenkripsi lokal, ditandatangani dengan Android Keystore ES256, dan Anda berhak menarik persetujuan untuk perekaman berikutnya kapan saja.',
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: brandMuted,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          const Text(
                            'Bagian 2 · Persetujuan Perekaman',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: brandInk,
                            ),
                          ),
                          const SizedBox(height: 10),
                          _PrivacyConsentTile(
                            title: '1. Perekaman Video & Telemetri IMU',
                            subtitle:
                                'Mengizinkan perekaman video aktivitas kerja landscape dan sensor gerak perangkat saat sesi rekam aktif.',
                            value: _videoAndImu,
                            onChanged: (v) => setState(() => _videoAndImu = v),
                          ),
                          const SizedBox(height: 10),
                          _PrivacyConsentTile(
                            title: '2. Perekaman Audio & Narasi',
                            subtitle:
                                'Mengizinkan perekaman suara narasi proses kerja untuk keperluan anotasi dan verifikasi langkah tugas.',
                            value: _audioNarration,
                            onChanged: (v) =>
                                setState(() => _audioNarration = v),
                          ),
                          const SizedBox(height: 10),
                          _PrivacyConsentTile(
                            title: '3. Pemrosesan & Anonimisasi Dataset AI',
                            subtitle:
                                'Mengizinkan penggunaan klip yang telah melewati penyaringan privasi untuk riset serta pelatihan model AI/robotika.',
                            value: _aiDataset,
                            onChanged: (v) => setState(() => _aiDataset = v),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        border: Border(top: BorderSide(color: brandLine)),
                      ),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () async {
                            await LegalRepository.saveConsentState(
                              state.copyWith(
                                consentVideoAndImu: _videoAndImu,
                                consentAudioNarration: _audioNarration,
                                consentAiDataset: _aiDataset,
                              ),
                            );
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Pilihan privasi berhasil disimpan.',
                                ),
                              ),
                            );
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: brandDeepBlue,
                            padding: const EdgeInsets.symmetric(vertical: 15),
                            shape: const StadiumBorder(),
                          ),
                          child: const Text(
                            'Simpan Pilihan Privasi',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _LegalHeader extends StatelessWidget {
  const _LegalHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Material(
          color: brandSurfaceSoft,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.pop(context),
            child: const SizedBox(
              width: 40,
              height: 40,
              child: Icon(
                Icons.arrow_back_rounded,
                color: brandInk,
                size: 20,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        const KameraKitaBrandTitle(),
      ],
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.title,
    required this.subtitle,
    required this.accepted,
  });

  final String title;
  final String subtitle;
  final bool accepted;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: accepted ? const Color(0xFFECFDF5) : brandSky,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: accepted
              ? const Color(0xFFA7F3D0)
              : brandBlue.withValues(alpha: 0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: accepted ? const Color(0xFF065F46) : brandDeepBlue,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12.5,
              color: accepted ? const Color(0xFF047857) : brandBlue,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _BulletSection extends StatelessWidget {
  const _BulletSection({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Icon(Icons.circle, size: 5, color: brandMuted),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                fontSize: 13.5,
                color: brandMuted,
                height: 1.45,
              ),
              children: [
                TextSpan(
                  text: '$title. ',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: brandInk,
                  ),
                ),
                TextSpan(text: body),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PrivacyConsentTile extends StatelessWidget {
  const _PrivacyConsentTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: brandSurfaceSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: brandInk,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: brandMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Switch(
            value: value,
            onChanged: onChanged,
            activeThumbColor: Colors.white,
            activeTrackColor: brandDeepBlue,
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFCBD5E1),
            trackOutlineColor: WidgetStateProperty.all(Colors.transparent),
          ),
        ],
      ),
    );
  }
}
