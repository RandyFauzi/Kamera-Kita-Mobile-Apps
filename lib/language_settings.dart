import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'api_client.dart';
import 'auth_screen.dart';
import 'capture_theme.dart';
import 'contributor_profile.dart';
import 'legal_privacy.dart';
import 'notification_settings.dart';
import 'support_chat.dart';
import 'task_catalog.dart';

class AppLanguage {
  const AppLanguage({
    required this.code,
    required this.shortCode,
    required this.name,
    required this.flag,
  });

  final String code;
  final String shortCode;
  final String name;
  final String flag;
}

const List<AppLanguage> supportedAppLanguages = [
  AppLanguage(code: 'id', shortCode: 'ID', name: 'Bahasa Indonesia', flag: '🇮🇩'),
  AppLanguage(code: 'en', shortCode: 'EN', name: 'English', flag: '🇺🇸'),
  AppLanguage(code: 'es', shortCode: 'ES', name: 'Español', flag: '🇪🇸'),
  AppLanguage(
    code: 'pt',
    shortCode: 'PT',
    name: 'Português (Brasil)',
    flag: '🇧🇷',
  ),
  AppLanguage(code: 'zh', shortCode: 'ZH', name: '中文', flag: '🇨🇳'),
  AppLanguage(code: 'vi', shortCode: 'VI', name: 'Tiếng Việt', flag: '🇻🇳'),
  AppLanguage(code: 'tl', shortCode: 'TL', name: 'Tagalog', flag: '🇵🇭'),
  AppLanguage(code: 'hi', shortCode: 'HI', name: 'हिन्दी', flag: '🇮🇳'),
];

final ValueNotifier<AppLanguage> appLanguageNotifier =
    ValueNotifier<AppLanguage>(supportedAppLanguages.first);

class LanguageRepository {
  static AppLanguage? findByCode(String? code) {
    if (code == null || code.isEmpty) return null;
    final normalized = code.trim().toLowerCase();
    for (final lang in supportedAppLanguages) {
      if (lang.code == normalized) return lang;
    }
    return null;
  }

  /// Syncs the user's preferred language from the backend database.
  static Future<void> fetchPreferredLanguage({Dio? client}) async {
    if ((kIsWeb || !ApiClient.instance.isAuthenticated) && client == null) {
      return;
    }
    try {
      final dio = client ?? ApiClient.instance.dio;
      final res = await dio.get<dynamic>('/mobile/preferences/language');
      final data = res.data;
      final code = data is Map
          ? (data['language'] ?? (data['data'] is Map ? data['data']['language'] : null))
              ?.toString()
          : null;
      final matched = findByCode(code);
      if (matched != null && matched.code != appLanguageNotifier.value.code) {
        appLanguageNotifier.value = matched;
        TaskCatalogRepository.invalidateCache();
      }
    } catch (_) {
      // Offline or test environment: keep current local selection.
    }
  }

  /// Updates active app language, invalidates task cache, and persists to backend.
  static Future<void> selectLanguage(AppLanguage lang, {Dio? client}) async {
    appLanguageNotifier.value = lang;
    TaskCatalogRepository.invalidateCache();

    if ((kIsWeb || !ApiClient.instance.isAuthenticated) && client == null) {
      return;
    }
    try {
      final dio = client ?? ApiClient.instance.dio;
      await dio.patch<dynamic>(
        '/mobile/preferences/language',
        data: {'language': lang.code},
      );
    } catch (_) {
      // Offline or test environment: state remains updated locally.
    }
  }
}

Future<AppLanguage?> showLanguagePickerSheet(BuildContext context) {
  return showModalBottomSheet<AppLanguage>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _LanguagePickerSheet(),
  );
}

class _LanguagePickerSheet extends StatefulWidget {
  const _LanguagePickerSheet();

  @override
  State<_LanguagePickerSheet> createState() => _LanguagePickerSheetState();
}

class _LanguagePickerSheetState extends State<_LanguagePickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final normalized = _query.trim().toLowerCase();
    final filtered = supportedAppLanguages.where((lang) {
      if (normalized.isEmpty) return true;
      return lang.name.toLowerCase().contains(normalized) ||
          lang.shortCode.toLowerCase().contains(normalized);
    }).toList();

    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            10,
            20,
            16 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: brandLine,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              // Close button row
              Align(
                alignment: Alignment.centerRight,
                child: Material(
                  color: brandSurfaceSoft,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => Navigator.pop(context),
                    child: const SizedBox(
                      width: 38,
                      height: 38,
                      child: Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: brandInk,
                      ),
                    ),
                  ),
                ),
              ),
              const Text(
                'Pilih Bahasa',
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  color: brandInk,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 14),
              // Search bar
              TextField(
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Cari bahasa',
                  hintStyle: const TextStyle(
                    color: brandMuted,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: brandMuted,
                    size: 20,
                  ),
                  filled: true,
                  fillColor: brandSurfaceSoft,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Language cards list
              Flexible(
                child: ValueListenableBuilder<AppLanguage>(
                  valueListenable: appLanguageNotifier,
                  builder: (context, selected, _) {
                    if (filtered.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 28),
                        child: Text(
                          'Bahasa tidak ditemukan.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: brandMuted, fontSize: 14),
                        ),
                      );
                    }
                    return ListView.separated(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final lang = filtered[index];
                        final isSelected = lang.code == selected.code;
                        return Material(
                          color: isSelected ? brandSky : Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: () {
                              LanguageRepository.selectLanguage(lang);
                              Navigator.pop(context, lang);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: isSelected ? brandBlue : brandLine,
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 24,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: brandSurfaceSoft,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: brandLine.withValues(alpha: 0.7),
                                      ),
                                    ),
                                    child: Text(
                                      lang.flag,
                                      style: const TextStyle(fontSize: 16),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Text(
                                      lang.name,
                                      style: TextStyle(
                                        fontSize: 15.5,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w600,
                                        color: brandInk,
                                      ),
                                    ),
                                  ),
                                  if (isSelected)
                                    Container(
                                      width: 24,
                                      height: 24,
                                      decoration: const BoxDecoration(
                                        color: brandDeepBlue,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.check_rounded,
                                        size: 15,
                                        color: Colors.white,
                                      ),
                                    )
                                  else
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 22,
                                      color: brandMuted,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.onOpenHistory,
    required this.onOpenPortal,
  });

  final VoidCallback onOpenHistory;
  final VoidCallback onOpenPortal;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: brandInk),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Pengaturan',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: brandInk,
          ),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              const Text(
                'Preferensi',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: brandMuted,
                ),
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<AppLanguage>(
                valueListenable: appLanguageNotifier,
                builder: (context, lang, _) {
                  return Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () => showLanguagePickerSheet(context),
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: brandLine),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: brandSky,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.language_rounded,
                                color: brandBlue,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Bahasa',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: brandInk,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${lang.flag}  ${lang.name}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      color: brandMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: brandMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              ValueListenableBuilder<NotificationPreferences>(
                valueListenable: notificationPreferencesNotifier,
                builder: (context, prefs, _) {
                  return Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(18),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const NotificationSettingsScreen(),
                          ),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: brandLine),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: brandSky,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                Icons.notifications_rounded,
                                color: brandBlue,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Notifikasi',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: brandInk,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${prefs.activeCount} dari 7 saluran aktif',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      color: brandMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: brandMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 10),
              ValueListenableBuilder<ContributorProfile>(
                valueListenable: ContributorProfileRepository.notifier,
                builder: (context, profile, _) {
                  return Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: brandLine),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(
                            Icons.place_outlined,
                            color: brandBlue,
                          ),
                          title: const Text(
                            'Lokasi & Profil Kerja',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            profile.summaryLabel,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: brandMuted,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: brandMuted,
                          ),
                          onTap: () => showContributorProfileSheet(context),
                        ),
                        const Divider(height: 1, color: brandLine),
                        SwitchListTile(
                          secondary: const Icon(
                            Icons.menu_book_outlined,
                            color: brandBlue,
                          ),
                          title: const Text(
                            'Panduan SOP Pra-Rekam',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: const Text(
                            'Tampilkan pengingat sebelum membuka kamera',
                            style: TextStyle(fontSize: 12.5, color: brandMuted),
                          ),
                          value: !profile.skipSop,
                          onChanged: (show) => ContributorProfileRepository.save(
                            profile.copyWith(skipSop: !show),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
              const Text(
                'Hukum & Privasi',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: brandMuted,
                ),
              ),
              const SizedBox(height: 8),
              ValueListenableBuilder<LegalConsentState>(
                valueListenable: legalConsentNotifier,
                builder: (context, legal, _) {
                  return Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: brandLine),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        ListTile(
                          leading: const Icon(
                            Icons.description_outlined,
                            color: brandBlue,
                          ),
                          title: const Text(
                            'Ketentuan penggunaan',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            legal.termsAccepted
                                ? 'Disetujui · v${legal.termsVersion}'
                                : 'Belum disetujui · v${legal.termsVersion}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: brandMuted,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: brandMuted,
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const TermsOfUseScreen(),
                              ),
                            );
                          },
                        ),
                        const Divider(height: 1, color: brandLine),
                        ListTile(
                          leading: const Icon(
                            Icons.privacy_tip_outlined,
                            color: brandBlue,
                          ),
                          title: const Text(
                            'Pilihan privasi',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${legal.privacyConsentCount} dari 3 persetujuan aktif',
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: brandMuted,
                            ),
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: brandMuted,
                          ),
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const PrivacyChoicesScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
              const Text(
                'Aplikasi & Keamanan',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: brandMuted,
                ),
              ),
              const SizedBox(height: 8),
              Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: const BorderSide(color: brandLine),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.history_rounded,
                        color: brandBlue,
                      ),
                      title: const Text(
                        'Riwayat Rekaman',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: brandMuted,
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        onOpenHistory();
                      },
                    ),
                    const Divider(height: 1, color: brandLine),
                    ListTile(
                      leading: const Icon(
                        Icons.cloud_upload_rounded,
                        color: brandBlue,
                      ),
                      title: const Text(
                        'Portal Admin KameraKita',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: brandMuted,
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        onOpenPortal();
                      },
                    ),
                    const Divider(height: 1, color: brandLine),
                    ListTile(
                      leading: const Icon(
                        Icons.support_agent_rounded,
                        color: brandBlue,
                      ),
                      title: const Text(
                        'Bantuan & Support',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Chat langsung & pusat bantuan KameraKita',
                        style: TextStyle(fontSize: 12.5, color: brandMuted),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: brandMuted,
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SupportChatScreen(),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1, color: brandLine),
                    const ListTile(
                      leading: Icon(
                        Icons.verified_user_rounded,
                        color: brandDeepBlue,
                      ),
                      title: Text(
                        'Versi KameraKita AI · Schema V3.2',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Rekaman disimpan terenkripsi lokal & diverifikasi dengan Android Keystore ES256.',
                        style: TextStyle(fontSize: 12.5, color: brandMuted),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              ValueListenableBuilder<String?>(
                valueListenable: ApiClient.instance.tokenNotifier,
                builder: (context, token, _) {
                  final loggedIn = token != null;
                  return Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                      side: const BorderSide(color: brandLine),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      leading: Icon(
                        loggedIn ? Icons.logout_rounded : Icons.login_rounded,
                        color: loggedIn ? const Color(0xFFB91C1C) : brandBlue,
                      ),
                      title: Text(
                        loggedIn ? 'Keluar' : 'Masuk / Daftar (Email OTP)',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color:
                              loggedIn ? const Color(0xFFB91C1C) : brandInk,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: brandMuted,
                      ),
                      onTap: () async {
                        if (loggedIn) {
                          await ApiClient.instance.logout();
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Berhasil keluar dari akun.'),
                              ),
                            );
                            Navigator.of(context).popUntil(
                              (route) => route.isFirst,
                            );
                          }
                        } else {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const AuthScreen(),
                            ),
                          );
                        }
                      },
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
