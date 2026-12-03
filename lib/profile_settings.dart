import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'capture_theme.dart';

class ProfileTab extends StatelessWidget {
  const ProfileTab({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profil')),
    body: _ContentList(
      children: [
        const _InfoCard(
          icon: Icons.person_outline_rounded,
          title: 'Profil kontributor',
          subtitle: 'Pengaturan akun dan aplikasi KameraKita Mobile.',
        ),
        const SizedBox(height: 18),
        _MenuTile(
          label: 'Pengaturan',
          icon: Icons.settings_outlined,
          onTap: () => Navigator.of(context).push<void>(
            MaterialPageRoute(builder: (_) => const _SettingsPage()),
          ),
        ),
      ],
    ),
  );
}

class _SettingsPage extends StatefulWidget {
  const _SettingsPage();

  @override
  State<_SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<_SettingsPage> {
  late final Future<String?> version = _readVersion();

  Future<String?> _readVersion() async {
    const channel = MethodChannel('kamerakita.ai/camera_sensor');
    return channel.invokeMethod<String>('appVersion');
  }

  void _showStatus(String label) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              const Text('Fitur ini belum tersedia di versi aplikasi ini.'),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Tutup'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menu(
    String label,
    IconData icon, {
    String? subtitle,
    bool destructive = false,
  }) => _MenuTile(
    label: label,
    icon: icon,
    subtitle: subtitle,
    destructive: destructive,
    onTap: () => _showStatus(label),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Pengaturan')),
    body: _ContentList(
      children: [
        const _InfoCard(
          icon: Icons.groups_outlined,
          title: 'Tim rekaman',
          subtitle: 'Informasi tim belum tersedia.',
        ),
        _MenuSection(
          title: 'Akun',
          children: [
            _MenuTile(
              label: 'Info Pribadi',
              icon: Icons.badge_outlined,
              onTap: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const _PersonalInfoPage()),
              ),
            ),
          ],
        ),
        _MenuSection(
          title: 'Preferensi',
          children: [
            _menu('Bahasa', Icons.language, subtitle: 'Bahasa Indonesia'),
            _menu('Notifikasi', Icons.notifications_none_rounded),
            _menu('Default Aplikasi', Icons.tune_rounded),
          ],
        ),
        _MenuSection(
          title: 'Rekaman',
          children: [
            _menu('Unggahan', Icons.video_file_outlined),
            _menu('Unggahan Kamera Wrist', Icons.upload_outlined),
          ],
        ),
        _MenuSection(
          title: 'Dukungan',
          children: [
            _menu('Dukungan Chat', Icons.chat_bubble_outline_rounded),
            _menu('Dukungan Discord', Icons.forum_outlined),
          ],
        ),
        _MenuSection(
          title: 'Hukum',
          children: [
            _menu('Ketentuan penggunaan', Icons.description_outlined),
            _menu('Pilihan privasi', Icons.shield_outlined),
            _menu('Kebijakan Privasi', Icons.policy_outlined),
          ],
        ),
        _MenuSection(
          title: 'Tindakan akun',
          children: [
            _menu('Keluar', Icons.logout_rounded),
            _menu(
              'Hapus Akun',
              Icons.delete_outline_rounded,
              destructive: true,
            ),
          ],
        ),
        FutureBuilder<String?>(
          future: version,
          builder: (context, snapshot) {
            final value = snapshot.data;
            if (value == null || value.isEmpty) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.only(top: 24),
              child: Text(
                'Versi $value',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            );
          },
        ),
      ],
    ),
  );
}

class _PersonalInfoPage extends StatelessWidget {
  const _PersonalInfoPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Info Pribadi')),
    body: _ContentList(
      children: [
        const _InfoCard(
          icon: Icons.badge_outlined,
          title: 'Data akun',
          subtitle: 'Data profil dari server belum tersedia di halaman ini.',
        ),
        const SizedBox(height: 18),
        for (final field in const [
          'Nama Depan',
          'Nama Belakang',
          'Nama Pengguna',
          'Email',
          'Tanggal Lahir',
          'Tinggi Badan',
          'Kode Akses',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                title: Text(field),
                subtitle: const Text('Belum tersedia'),
              ),
            ),
          ),
      ],
    ),
  );
}

class _ContentList extends StatelessWidget {
  const _ContentList({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          children: children,
        ),
      ),
    ),
  );
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    return Card(
      color: color.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              backgroundColor: color.surface,
              foregroundColor: color.primary,
              child: Icon(icon),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(subtitle, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuSection extends StatelessWidget {
  const _MenuSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        const SizedBox(height: 8),
        for (final child in children)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: child),
      ],
    ),
  );
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.label,
    required this.icon,
    required this.onTap,
    this.subtitle,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String? subtitle;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        minTileHeight: 66,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: destructive
              ? colors.errorContainer
              : colors.secondaryContainer,
          foregroundColor: destructive ? colors.error : colors.primary,
          child: Icon(icon, size: 22),
        ),
        title: Text(
          label,
          style: theme.textTheme.titleMedium?.copyWith(
            color: destructive ? colors.error : colors.onSurface,
          ),
        ),
        subtitle: subtitle == null ? null : Text(subtitle!),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}
