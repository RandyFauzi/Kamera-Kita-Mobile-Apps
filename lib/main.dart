import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api_client.dart';
import 'auth_screen.dart';
import 'contributor_profile.dart';
import 'recording.dart';
import 'capture_setup.dart';
import 'capture_theme.dart';
import 'clear_glass.dart';
import 'glass_bottom_nav.dart';
import 'language_settings.dart';
import 'legal_privacy.dart';
import 'notification_settings.dart';
import 'onboarding_screen.dart';
import 'upload_queue.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    ApiClient.instance.restoreSession(),
    ContributorProfileRepository.load(),
  ]);
  LanguageRepository.fetchPreferredLanguage();
  NotificationRepository.fetchPreferences();
  LegalRepository.fetchConsentStatus();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const KameraKitaApp(requireAuth: true));
}

class KameraKitaApp extends StatelessWidget {
  const KameraKitaApp({super.key, this.requireAuth = false});

  final bool requireAuth;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KameraKita AI',
      theme: cameraTheme(),
      home: requireAuth
          ? ValueListenableBuilder<String?>(
              valueListenable: ApiClient.instance.tokenNotifier,
              builder: (_, token, _) =>
                  (token == null || token.isEmpty)
                      ? const OnboardingScreen()
                      : const MainScreen(),
            )
          : const MainScreen(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int index = 0;
  static const destinations = [
    GlassNavDestination(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'Beranda',
    ),
    GlassNavDestination(
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
      label: 'Profil',
    ),
  ];

  void _openHistory() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(builder: (_) => const RecordingHistory()),
    );
  }

  static Uri _adminPortalUri() {
    const endpoint = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'https://mobile.kamerakita.com/api',
    );
    return Uri.parse(
      '${endpoint.replaceFirst(RegExp(r'/api/?$'), '')}/admin',
    );
  }

  Future<void> _openPilotPortal() async {
    final portal = _adminPortalUri();
    try {
      await const MethodChannel('kamerakita.ai/camera_sensor')
          .invokeMethod('openPilot', portal.toString());
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Buka portal admin di $portal')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    final pages = [
      CaptureTasks(onOpenUpload: _openHistory),
      ProfileDashboard(
        onOpenHistory: _openHistory,
        onOpenPortal: _openPilotPortal,
      ),
    ];
    return Scaffold(
      extendBody: !wide,
      body: SafeArea(
        bottom: false,
        child: Row(
          children: [
            if (wide)
              NavigationRail(
                selectedIndex: index,
                onDestinationSelected: (v) => setState(() => index = v),
                backgroundColor: Colors.white,
                indicatorColor: brandSky,
                selectedIconTheme: const IconThemeData(color: brandBlue),
                selectedLabelTextStyle: const TextStyle(
                  color: brandBlue,
                  fontWeight: FontWeight.w700,
                ),
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final d in destinations)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.activeIcon),
                      label: Text(d.label),
                    ),
                ],
              ),
            Expanded(
              key: const ValueKey('workspace'),
              child: IndexedStack(index: index, children: pages),
            ),
          ],
        ),
      ),
      bottomNavigationBar: wide
          ? null
          : Align(
              alignment: Alignment.bottomCenter,
              heightFactor: 1,
              child: GlassBottomNavBar(
                selectedIndex: index,
                onDestinationSelected: (v) => setState(() => index = v),
                destinations: destinations,
              ),
            ),
    );
  }
}

class ProfileDashboard extends StatelessWidget {
  const ProfileDashboard({
    super.key,
    required this.onOpenHistory,
    required this.onOpenPortal,
  });

  final VoidCallback onOpenHistory;
  final VoidCallback onOpenPortal;

  void _showSummaryHelp(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Ringkasan Jam Perekaman'),
        content: const Text(
          'Jam produksi dan jam disetujui dihitung dari rekaman KameraKita yang lolos pemeriksaan teknis (1080p, 30/60 FPS konstan, IMU lengkap) serta tinjauan server.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  void _showSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SettingsScreen(
          onOpenHistory: onOpenHistory,
          onOpenPortal: onOpenPortal,
        ),
      ),
    );
  }

  Future<(List<dynamic>, ServerClipsSnapshot)> _loadDashboardData() async {
    final localFuture = kIsWeb
        ? Future.value(const <dynamic>[])
        : const MethodChannel('kamerakita.ai/camera_sensor')
              .invokeListMethod<dynamic>('history')
              .then<List<dynamic>>((v) => v ?? const [])
              .catchError((Object _) => const <dynamic>[]);
    final results = await Future.wait<dynamic>([
      localFuture,
      ServerClipStatusRepository.fetch(),
    ]);
    return (
      results[0] as List<dynamic>,
      results[1] as ServerClipsSnapshot,
    );
  }

  static String _formatHours(double hours) {
    if (hours <= 0) return '0.0h';
    if (hours < 0.1) return '${hours.toStringAsFixed(2)}h';
    return '${hours.toStringAsFixed(1)}h';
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
            CircleHeaderButton(
              icon: Icons.settings_rounded,
              tooltip: 'Pengaturan',
              onPressed: () => _showSettings(context),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: CircleHeaderButton(
                icon: Icons.cloud_upload_rounded,
                tooltip: 'Portal Admin KameraKita',
                onPressed: onOpenPortal,
              ),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ValueListenableBuilder<Map<String, dynamic>?>(
              valueListenable: ApiClient.instance.userNotifier,
              builder: (context, currentUser, _) => ValueListenableBuilder<int>(
                valueListenable: historyRevision,
                builder: (context, _, _) =>
                    FutureBuilder<(List<dynamic>, ServerClipsSnapshot)>(
                  future: _loadDashboardData(),
                  builder: (context, snapshot) {
                    final rawLocalClips = snapshot.data?.$1 ?? const [];
                    final server =
                        snapshot.data?.$2 ?? const ServerClipsSnapshot();
                    final clips = AccountClipHistory.filterLocalClips(
                      rawLocalClips,
                      currentUser: currentUser,
                      serverSnapshot: server,
                    );
                    final mergedClips = AccountClipHistory.mergeLocalAndServer(
                      localClips: rawLocalClips,
                      serverSnapshot: server,
                      currentUser: currentUser,
                    );
                    var localOnlyMs = 0;
                    var localUploadedMs = 0;
                    var localRejectedMs = 0;
                    for (final raw in clips) {
                      final id = (raw['id'] ?? '').toString().toLowerCase();
                      final ms = (raw['duration_ms'] as num?)?.toInt() ?? 0;
                      if (!server.byId.containsKey(id)) {
                        localOnlyMs += ms;
                      }
                      if (raw['uploaded'] == true) localUploadedMs += ms;
                      if (raw['local_result'] == 'Perlu perbaikan') {
                        localRejectedMs += ms;
                      }
                    }
                    final serverProdMs = (server.uploadedSeconds * 1000).round();
                    final productionHours =
                        (serverProdMs + localOnlyMs) / 3600000.0;
                    final uploadedHours =
                        (server.uploadedSeconds > 0
                                ? server.uploadedSeconds / 3600.0
                                : localUploadedMs / 3600000.0);
                    final rejectedHours =
                        (server.rejectedSeconds > 0
                                ? server.rejectedSeconds / 3600.0
                                : localRejectedMs / 3600000.0);
                    final approvedHours = server.approvedSeconds / 3600.0;
                    final progressFraction =
                        (approvedHours / 50.0).clamp(0.0, 1.0);

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
                    children: [
                      ValueListenableBuilder<Map<String, dynamic>?>(
                        valueListenable: ApiClient.instance.userNotifier,
                        builder: (context, user, _) =>
                            ValueListenableBuilder<ContributorProfile>(
                              valueListenable:
                                  ContributorProfileRepository.notifier,
                              builder: (context, profile, _) => Container(
                                margin: const EdgeInsets.only(bottom: 14),
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: brandLine.withValues(alpha: 0.8),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          backgroundColor: brandSky,
                                          foregroundColor: brandBlue,
                                          child: Icon(
                                            user != null
                                                ? Icons.verified_user_outlined
                                                : Icons.person_outline_rounded,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                user != null
                                                    ? (user['name']
                                                              as String? ??
                                                          user['email']
                                                              as String? ??
                                                          'Kontributor')
                                                    : 'Belum masuk akun',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 15,
                                                  color: brandInk,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                profile.summaryLabel,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  color: brandMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (user == null)
                                          FilledButton(
                                            onPressed: () => Navigator.push(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    const AuthScreen(),
                                              ),
                                            ),
                                            child: const Text('Masuk'),
                                          )
                                        else
                                          TextButton(
                                            onPressed: () =>
                                                showContributorProfileSheet(
                                                  context,
                                                ),
                                            child: const Text('Ubah'),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total keseluruhan · Jam disetujui',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: brandMuted,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              '${_formatHours(approvedHours)} / 50h',
                              style: const TextStyle(
                                fontSize: 34,
                                height: 1.1,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                                color: brandInk,
                              ),
                            ),
                            const SizedBox(height: 18),
                            LayoutBuilder(
                              builder: (context, constraints) => Container(
                                height: 8,
                                width: double.infinity,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE2E8F0),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  width: (constraints.maxWidth *
                                          progressFraction)
                                      .clamp(18.0, constraints.maxWidth),
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0EA5E9),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Total keseluruhan',
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontSize: 22),
                            ),
                          ),
                          InkWell(
                            onTap: () => _showSummaryHelp(context),
                            borderRadius: BorderRadius.circular(20),
                            child: const Padding(
                              padding: EdgeInsets.all(4),
                              child: Icon(
                                Icons.help_rounded,
                                size: 22,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: _StatCard(
                              label: 'Jam produksi',
                              value: _formatHours(productionHours),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _StatCard(
                              label: 'Jam terunggah',
                              value: _formatHours(uploadedHours),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _StatCard(
                        label: 'Jam ditolak',
                        value: _formatHours(rejectedHours),
                      ),
                      const SizedBox(height: 14),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0xFFF0F9FF),
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: const Color(
                              0xFFBAE6FD,
                            ).withValues(alpha: 0.75),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: brandBlue.withValues(alpha: 0.05),
                              blurRadius: 16,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(22),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: onOpenHistory,
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Skor perekaman',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                            color: brandInk,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          mergedClips.isEmpty
                                              ? '—'
                                              : '${mergedClips.length} klip',
                                          style: const TextStyle(
                                            fontSize: 26,
                                            fontWeight: FontWeight.w800,
                                            color: brandInk,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          mergedClips.isEmpty
                                              ? 'Rekam tugas untuk membukanya'
                                              : 'Ketuk untuk lihat riwayat & QC',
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
                                    size: 24,
                                    color: Color(0xFF0284C7),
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
            ),
          ),
        ),
      ),
    ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: brandLine.withValues(alpha: 0.8)),
        boxShadow: [
          BoxShadow(
            color: brandInk.withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: brandMuted,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 28,
              height: 1.1,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: brandInk,
            ),
          ),
        ],
      ),
    );
  }
}

class UploadsTab extends StatefulWidget {
  const UploadsTab({super.key});
  @override
  State<UploadsTab> createState() => _UploadsTabState();
}

class _UploadsTabState extends State<UploadsTab> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const KameraKitaBrandTitle(section: 'Pengiriman'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 112),
            children: [
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: brandSky,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.inventory_2_outlined,
                      color: brandBlue,
                    ),
                  ),
                  title: const Text(
                    'Batch KameraKita',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Pilih revisi dan unduh ZIP melalui portal admin.',
                  ),
                  trailing: const Icon(Icons.open_in_new, color: brandBlue),
                  onTap: () async {
                    final portal = _MainScreenState._adminPortalUri();
                    try {
                      await const MethodChannel('kamerakita.ai/camera_sensor')
                          .invokeMethod('openPilot', portal.toString());
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Buka portal admin di $portal')),
                        );
                      }
                    }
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
