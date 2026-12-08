import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import 'capture_theme.dart';
import 'clip_review.dart';

class SubAccountInfo {
  const SubAccountInfo({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.status,
    required this.totalClips,
    required this.approvedHours,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final String status;
  final int totalClips;
  final double approvedHours;

  factory SubAccountInfo.fromJson(Map<String, dynamic> json) {
    return SubAccountInfo(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Sub-Akun').toString(),
      email: (json['email'] ?? '-').toString(),
      role: (json['role'] ?? 'contributor').toString(),
      status: (json['status'] ?? 'active').toString(),
      totalClips: (json['total_clips'] as num?)?.toInt() ?? 0,
      approvedHours: (json['approved_hours'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class ParentAccountInfo {
  const ParentAccountInfo({
    required this.id,
    required this.name,
    required this.email,
    required this.organization,
    required this.status,
    required this.subAccounts,
  });

  final String id;
  final String name;
  final String email;
  final String organization;
  final String status;
  final List<SubAccountInfo> subAccounts;

  factory ParentAccountInfo.fromJson(Map<String, dynamic> json) {
    final subsRaw = json['sub_accounts'] ?? json['subAccounts'];
    return ParentAccountInfo(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Akun Induk').toString(),
      email: (json['email'] ?? '-').toString(),
      organization: (json['organization'] ?? 'Mitra Pilot 1618').toString(),
      status: (json['status'] ?? 'active').toString(),
      subAccounts: subsRaw is List
          ? subsRaw
              .whereType<Map>()
              .map((e) => SubAccountInfo.fromJson(Map<String, dynamic>.from(e)))
              .toList()
          : const [],
    );
  }
}

class AdminAccessDeniedException implements Exception {
  const AdminAccessDeniedException(this.message);

  final String message;

  @override
  String toString() => message;
}

class AdminAccountRepository {
  /// Fetches parent accounts and their sub-accounts from the database.
  /// Strictly gated to authenticated Admin sessions and read-only.
  static Future<List<ParentAccountInfo>> fetchParentAccounts({
    Dio? client,
    bool? isAdminOverride,
  }) async {
    final dio = client ?? ArchiveSession.client;
    final isAdmin = isAdminOverride ?? ArchiveSession.isAdmin;

    if (dio == null || !isAdmin) {
      throw const AdminAccessDeniedException(
        'Akses ditolak: fitur ini khusus untuk akun Admin.',
      );
    }

    try {
      final res = await dio.get<dynamic>('/mobile/admin/parent-accounts');
      final raw = res.data;
      final list = raw is Map
          ? (raw['parent_accounts'] ?? raw['data'])
          : raw;
      if (list is! List) return const [];
      return list
          .whereType<Map>()
          .map((e) => ParentAccountInfo.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) {
        if (client == null) ArchiveSession.clear();
        throw const AdminAccessDeniedException(
          'Sesi tidak memiliki izin Admin (401/403).',
        );
      }
      rethrow;
    }
  }
}

class AdminParentAccountsScreen extends StatefulWidget {
  const AdminParentAccountsScreen({super.key});

  @override
  State<AdminParentAccountsScreen> createState() =>
      _AdminParentAccountsScreenState();
}

class _AdminParentAccountsScreenState extends State<AdminParentAccountsScreen> {
  List<ParentAccountInfo> _accounts = const [];
  bool _loading = false;
  String? _error;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    if (ArchiveSession.client != null && ArchiveSession.isAdmin) {
      _loadAccounts();
    }
  }

  Future<void> _loadAccounts() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await AdminAccountRepository.fetchParentAccounts();
      if (!mounted) return;
      setState(() {
        _accounts = data;
        _loading = false;
      });
    } on AdminAccessDeniedException catch (e) {
      if (!mounted) return;
      setState(() {
        _accounts = const [];
        _loading = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _accounts = const [];
        _loading = false;
        _error =
            'Gagal memuat daftar akun induk dari server. Periksa koneksi atau endpoint backend.';
      });
    }
  }

  Future<void> _loginAsAdmin() async {
    try {
      ArchiveSession.clear();
      final client = await ArchiveSession.connect(context);
      if (!mounted || client == null) return;
      if (!ArchiveSession.isAdmin) {
        ArchiveSession.clear();
        setState(() {
          _accounts = const [];
          _error =
              'Akun tersebut bukan Admin. Sesi ditutup untuk mencegah kebocoran akses.';
        });
        return;
      }
      await _loadAccounts();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _accounts = const [];
        _error = 'Login gagal atau dibatalkan.';
      });
    }
  }

  void _lockSession() {
    ArchiveSession.clear();
    setState(() {
      _accounts = const [];
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isAuthorized = ArchiveSession.client != null && ArchiveSession.isAdmin;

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
          'Akun Induk & Sub-Akun',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: brandInk,
          ),
        ),
        actions: [
          if (isAuthorized)
            IconButton(
              tooltip: 'Kunci Sesi Admin',
              icon: const Icon(Icons.lock_outline_rounded, color: brandDeepBlue),
              onPressed: _lockSession,
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: !isAuthorized ? _buildAdminGate() : _buildAccountsList(),
        ),
      ),
    );
  }

  Widget _buildAdminGate() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: brandLine),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: brandSky,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.admin_panel_settings_rounded,
                size: 28,
                color: brandDeepBlue,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Akses Khusus Admin (Read-Only)',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: brandInk,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Halaman ini hanya menampilkan Akun Induk dan daftar Sub-Akun dari database untuk akun Admin terverifikasi. Pengguna biasa tidak dapat melihat atau mengubah akun.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: brandMuted,
                height: 1.45,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFFB91C1C),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _loginAsAdmin,
                icon: const Icon(Icons.login_rounded),
                label: const Text('Masuk sebagai Admin'),
                style: FilledButton.styleFrom(
                  backgroundColor: brandDeepBlue,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: const StadiumBorder(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountsList() {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _accounts.where((parent) {
      if (q.isEmpty) return true;
      if (parent.name.toLowerCase().contains(q) ||
          parent.email.toLowerCase().contains(q) ||
          parent.organization.toLowerCase().contains(q)) {
        return true;
      }
      return parent.subAccounts.any(
        (s) =>
            s.name.toLowerCase().contains(q) ||
            s.email.toLowerCase().contains(q),
      );
    }).toList();

    return RefreshIndicator(
      onRefresh: _loadAccounts,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: brandSky,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: brandBlue.withValues(alpha: 0.25)),
            ),
            child: const Row(
              children: [
                Icon(Icons.visibility_outlined, size: 18, color: brandDeepBlue),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Mode Inspeksi Read-Only · Akun user tidak dapat diubah atau dialihkan dari halaman ini.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: brandDeepBlue,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Cari akun induk atau sub-akun...',
              prefixIcon: const Icon(Icons.search_rounded, color: brandMuted),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: brandLine),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: brandLine),
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_error != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Column(
                children: [
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFB91C1C),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: _loadAccounts,
                    child: const Text('Coba lagi'),
                  ),
                ],
              ),
            )
          else if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Text(
                'Belum ada Akun Induk yang ditemukan.',
                textAlign: TextAlign.center,
                style: TextStyle(color: brandMuted, fontSize: 14),
              ),
            )
          else
            for (final parent in filtered) ...[
              _ParentAccountCard(parent: parent),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _ParentAccountCard extends StatelessWidget {
  const _ParentAccountCard({required this.parent});

  final ParentAccountInfo parent;

  @override
  Widget build(BuildContext context) {
    final isActive = parent.status.toLowerCase() == 'active';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: brandLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: brandDeepBlue,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.corporate_fare_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      parent.name,
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: brandInk,
                      ),
                    ),
                    Text(
                      '${parent.email} · ${parent.organization}',
                      style: const TextStyle(fontSize: 12.5, color: brandMuted),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: isActive ? const Color(0xFFECFDF5) : brandSurfaceSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isActive ? 'Aktif' : parent.status,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: isActive ? const Color(0xFF047857) : brandMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: brandLine),
          const SizedBox(height: 10),
          Text(
            'Sub-Akun (${parent.subAccounts.length})',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: brandDeepBlue,
            ),
          ),
          const SizedBox(height: 8),
          if (parent.subAccounts.isEmpty)
            const Text(
              'Belum ada sub-akun terdaftar.',
              style: TextStyle(fontSize: 12.5, color: brandMuted),
            )
          else
            for (final sub in parent.subAccounts)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: brandSurfaceSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.person_outline_rounded,
                        size: 18,
                        color: brandBlue,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sub.name,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: brandInk,
                              ),
                            ),
                            Text(
                              '${sub.email} · ${sub.role}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: brandMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${sub.totalClips} klip',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: brandInk,
                            ),
                          ),
                          Text(
                            '${sub.approvedHours.toStringAsFixed(1)} jam',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: brandMuted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
