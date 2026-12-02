import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'capture_theme.dart';

class NotificationPreferences {
  const NotificationPreferences({
    this.pushTaskAndQc = true,
    this.pushCaptureAndImu = true,
    this.pushSystemAndUpload = true,
    this.emailSummaryAndPayout = true,
    this.emailProductUpdates = true,
    this.emailCommunityNews = false,
    this.smsUrgentAlerts = false,
  });

  final bool pushTaskAndQc;
  final bool pushCaptureAndImu;
  final bool pushSystemAndUpload;
  final bool emailSummaryAndPayout;
  final bool emailProductUpdates;
  final bool emailCommunityNews;
  final bool smsUrgentAlerts;

  int get activeCount => [
        pushTaskAndQc,
        pushCaptureAndImu,
        pushSystemAndUpload,
        emailSummaryAndPayout,
        emailProductUpdates,
        emailCommunityNews,
        smsUrgentAlerts,
      ].where((v) => v).length;

  NotificationPreferences copyWith({
    bool? pushTaskAndQc,
    bool? pushCaptureAndImu,
    bool? pushSystemAndUpload,
    bool? emailSummaryAndPayout,
    bool? emailProductUpdates,
    bool? emailCommunityNews,
    bool? smsUrgentAlerts,
  }) {
    return NotificationPreferences(
      pushTaskAndQc: pushTaskAndQc ?? this.pushTaskAndQc,
      pushCaptureAndImu: pushCaptureAndImu ?? this.pushCaptureAndImu,
      pushSystemAndUpload: pushSystemAndUpload ?? this.pushSystemAndUpload,
      emailSummaryAndPayout:
          emailSummaryAndPayout ?? this.emailSummaryAndPayout,
      emailProductUpdates: emailProductUpdates ?? this.emailProductUpdates,
      emailCommunityNews: emailCommunityNews ?? this.emailCommunityNews,
      smsUrgentAlerts: smsUrgentAlerts ?? this.smsUrgentAlerts,
    );
  }

  factory NotificationPreferences.fromJson(Map<String, dynamic> json) {
    bool readBool(String key, bool fallback) {
      final value = json[key];
      return value is bool ? value : fallback;
    }

    return NotificationPreferences(
      pushTaskAndQc: readBool('push_task_and_qc', true),
      pushCaptureAndImu: readBool('push_capture_and_imu', true),
      pushSystemAndUpload: readBool('push_system_and_upload', true),
      emailSummaryAndPayout: readBool('email_summary_and_payout', true),
      emailProductUpdates: readBool('email_product_updates', true),
      emailCommunityNews: readBool('email_community_news', false),
      smsUrgentAlerts: readBool('sms_urgent_alerts', false),
    );
  }

  Map<String, dynamic> toJson() => {
        'push_task_and_qc': pushTaskAndQc,
        'push_capture_and_imu': pushCaptureAndImu,
        'push_system_and_upload': pushSystemAndUpload,
        'email_summary_and_payout': emailSummaryAndPayout,
        'email_product_updates': emailProductUpdates,
        'email_community_news': emailCommunityNews,
        'sms_urgent_alerts': smsUrgentAlerts,
      };
}

final ValueNotifier<NotificationPreferences> notificationPreferencesNotifier =
    ValueNotifier<NotificationPreferences>(const NotificationPreferences());

class NotificationRepository {
  static const String _apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api',
  );

  static Future<void> fetchPreferences({Dio? client}) async {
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
      final res = await dio.get<dynamic>('/mobile/preferences/notifications');
      final raw = res.data is Map && (res.data as Map)['data'] is Map
          ? (res.data as Map)['data'] as Map
          : res.data;
      if (raw is Map) {
        notificationPreferencesNotifier.value =
            NotificationPreferences.fromJson(Map<String, dynamic>.from(raw));
      }
    } catch (_) {
      // Offline or test environment: keep current defaults/local state.
    }
  }

  static Future<void> updatePreferences(
    NotificationPreferences next, {
    Dio? client,
  }) async {
    notificationPreferencesNotifier.value = next;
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
        '/mobile/preferences/notifications',
        data: next.toJson(),
      );
    } catch (_) {
      // Offline or test environment: local state remains updated.
    }
  }
}

class NotificationSettingsScreen extends StatefulWidget {
  const NotificationSettingsScreen({super.key});

  @override
  State<NotificationSettingsScreen> createState() =>
      _NotificationSettingsScreenState();
}

class _NotificationSettingsScreenState
    extends State<NotificationSettingsScreen> {
  @override
  void initState() {
    super.initState();
    NotificationRepository.fetchPreferences();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ValueListenableBuilder<NotificationPreferences>(
              valueListenable: notificationPreferencesNotifier,
              builder: (context, prefs, _) {
                return ListView(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
                  children: [
                    // Top header matching reference with KameraKita branding
                    Row(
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
                    ),
                    const SizedBox(height: 18),
                    const Text(
                      'Notifikasi',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: brandInk,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Section 1: Notifikasi Push
                    const _SectionHeader(
                      icon: Icons.notifications_rounded,
                      title: 'Notifikasi Push',
                    ),
                    const SizedBox(height: 12),
                    _NotificationToggleCard(
                      title: 'Pembaruan Tugas & QC',
                      subtitle:
                          'Tugas baru dari dashboard, status review klip, dan hasil pengiriman',
                      value: prefs.pushTaskAndQc,
                      onChanged: (v) => NotificationRepository.updatePreferences(
                        prefs.copyWith(pushTaskAndQc: v),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _NotificationToggleCard(
                      title: 'Pengingat Perekaman & IMU',
                      subtitle:
                          'Pengingat opsional persiapan, kalibrasi IMU, dan deteksi kedua tangan',
                      value: prefs.pushCaptureAndImu,
                      onChanged: (v) => NotificationRepository.updatePreferences(
                        prefs.copyWith(pushCaptureAndImu: v),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _NotificationToggleCard(
                      title: 'Peringatan Sistem & Upload',
                      subtitle:
                          'Notifikasi aplikasi penting, status antrean upload, dan sinkronisasi',
                      value: prefs.pushSystemAndUpload,
                      onChanged: (v) => NotificationRepository.updatePreferences(
                        prefs.copyWith(pushSystemAndUpload: v),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Section 2: Email
                    const _SectionHeader(
                      icon: Icons.mail_rounded,
                      title: 'Email',
                    ),
                    const SizedBox(height: 12),
                    _NotificationToggleCard(
                      title: 'Ringkasan Produksi & Insentif',
                      subtitle:
                          'Laporan jam rekaman disetujui dan pembaruan pencairan Pilot 1618',
                      value: prefs.emailSummaryAndPayout,
                      onChanged: (v) => NotificationRepository.updatePreferences(
                        prefs.copyWith(emailSummaryAndPayout: v),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _NotificationToggleCard(
                      title: 'Pembaruan Produk',
                      subtitle:
                          'Fitur baru, pembaruan SOP perekaman, dan perubahan aplikasi',
                      value: prefs.emailProductUpdates,
                      onChanged: (v) => NotificationRepository.updatePreferences(
                        prefs.copyWith(emailProductUpdates: v),
                      ),
                    ),
                    const SizedBox(height: 10),
                    _NotificationToggleCard(
                      title: 'Berita Komunitas',
                      subtitle:
                          'Tips kualitas video, panduan lapangan, dan info dari komunitas',
                      value: prefs.emailCommunityNews,
                      onChanged: (v) => NotificationRepository.updatePreferences(
                        prefs.copyWith(emailCommunityNews: v),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // Section 3: SMS / WhatsApp
                    const _SectionHeader(
                      icon: Icons.sms_rounded,
                      title: 'SMS / WhatsApp',
                    ),
                    const SizedBox(height: 12),
                    _NotificationToggleCard(
                      title: 'Peringatan Mendesak & Revisi',
                      subtitle:
                          'Pesan teks untuk verifikasi akun atau revisi klip prioritas',
                      value: prefs.smsUrgentAlerts,
                      onChanged: (v) => NotificationRepository.updatePreferences(
                        prefs.copyWith(smsUrgentAlerts: v),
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

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 20, color: brandDeepBlue),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: brandInk,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }
}

class _NotificationToggleCard extends StatelessWidget {
  const _NotificationToggleCard({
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: brandSurfaceSoft,
        borderRadius: BorderRadius.circular(18),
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
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: brandInk,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: brandMuted,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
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
