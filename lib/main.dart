import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'recording.dart';
import 'capture_setup.dart';
import 'capture_theme.dart';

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
  static const pages = [CaptureTasks(), RecordingHistory(), UploadsTab()];
  static const destinations = [
    (Icons.assignment_outlined, 'Tugas'),
    (Icons.video_library_outlined, 'Riwayat'),
    (Icons.inventory_2_outlined, 'Pengiriman'),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.orientationOf(context) == Orientation.landscape;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Row(
          children: [
            if (wide)
              NavigationRail(
                selectedIndex: index,
                onDestinationSelected: (v) => setState(() => index = v),
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final d in destinations)
                    NavigationRailDestination(
                      icon: Icon(d.$1),
                      label: Text(d.$2),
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
          : NavigationBar(
              selectedIndex: index,
              onDestinationSelected: (v) => setState(() => index = v),
              destinations: [
                for (final d in destinations)
                  NavigationDestination(icon: Icon(d.$1), label: d.$2),
              ],
            ),
    );
  }
}

class UploadsTab extends StatefulWidget {
  const UploadsTab({Key? key}) : super(key: key);
  @override
  _UploadsTabState createState() => _UploadsTabState();
}

class _UploadsTabState extends State<UploadsTab> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengiriman')),
      body: ListTile(
        leading: const Icon(Icons.inventory_2_outlined),
        title: const Text('Batch pilot 1618'),
        subtitle: const Text(
          'Pilih revisi dan unduh ZIP melalui portal admin.',
        ),
        trailing: const Icon(Icons.open_in_new),
        onTap: () async {
          const endpoint = String.fromEnvironment(
            'API_BASE_URL',
            defaultValue: 'http://127.0.0.1:8000/api',
          );
          final portal = Uri.parse(
            endpoint.replaceFirst(RegExp(r'/api/?$'), '') +
                '/admin/skilled-trade/pilot',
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
    );
  }
}
