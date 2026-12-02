import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'recording.dart';
import 'capture_setup.dart';
import 'capture_theme.dart';
import 'clear_glass.dart';
import 'glass_bottom_nav.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const KameraKitaApp());
}

class KameraKitaApp extends StatelessWidget {
  const KameraKitaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'KameraKita AI',
      theme: cameraTheme(),
      home: const MainScreen(),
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

  Future<void> _openPilotPortal() async {
    const endpoint = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://127.0.0.1:8000/api',
    );
    final portal = Uri.parse(
      '${endpoint.replaceFirst(RegExp(r'/api/?$'), '')}/admin/skilled-trade/pilot',
    );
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
          'Jam produksi dan jam disetujui dihitung dari rekaman Pilot 1618 yang lolos pemeriksaan teknis (1080p, 30/60 FPS konstan, IMU lengkap) serta tinjauan server.',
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
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pengaturan KameraKita AI'),
        content: const Text(
          'Versi Pilot 1618 · Schema V3.2\nRekaman disimpan terenkripsi lokal dan diverifikasi dengan Android Keystore ES256.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              onOpenHistory();
            },
            child: const Text('Riwayat Rekaman'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Selesai'),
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
            CircleHeaderButton(
              icon: Icons.settings_rounded,
              tooltip: 'Pengaturan',
              onPressed: () => _showSettings(context),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: CircleHeaderButton(
                icon: Icons.cloud_upload_rounded,
                tooltip: 'Portal Admin Pilot 1618',
                onPressed: onOpenPortal,
              ),
            ),
          ],
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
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
                      const Text(
                        'Total keseluruhan · Jam disetujui',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                          color: brandMuted,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '0.0h / 50h',
                        style: TextStyle(
                          fontSize: 34,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.6,
                          color: brandInk,
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        height: 8,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE2E8F0),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.centerLeft,
                        child: Container(
                          width: 18,
                          height: 8,
                          decoration: BoxDecoration(
                            color: const Color(0xFF0EA5E9),
                            borderRadius: BorderRadius.circular(999),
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
                const Row(
                  children: [
                    Expanded(
                      child: _StatCard(label: 'Jam produksi', value: '0.0h'),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(label: 'Jam terunggah', value: '0.0h'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const _StatCard(label: 'Jam ditolak', value: '0.0h'),
                const SizedBox(height: 14),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F9FF),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: const Color(0xFFBAE6FD).withValues(alpha: 0.75),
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
                      child: const Padding(
                        padding: EdgeInsets.all(20),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Skor perekaman',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: brandInk,
                                    ),
                                  ),
                                  SizedBox(height: 6),
                                  Text(
                                    '—',
                                    style: TextStyle(
                                      fontSize: 26,
                                      fontWeight: FontWeight.w800,
                                      color: brandInk,
                                    ),
                                  ),
                                  SizedBox(height: 4),
                                  Text(
                                    'Rekam tugas untuk membukanya',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      color: brandMuted,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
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
                    'Batch pilot 1618',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Pilih revisi dan unduh ZIP melalui portal admin.',
                  ),
                  trailing: const Icon(Icons.open_in_new, color: brandBlue),
                  onTap: () async {
                    const endpoint = String.fromEnvironment(
                      'API_BASE_URL',
                      defaultValue: 'http://127.0.0.1:8000/api',
                    );
                    final portal = Uri.parse(
                      '${endpoint.replaceFirst(RegExp(r'/api/?$'), '')}/admin/skilled-trade/pilot',
                    );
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
