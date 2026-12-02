import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'capture_theme.dart';

class SupportMessage {
  const SupportMessage({
    required this.id,
    required this.text,
    required this.fromUser,
    required this.timestamp,
  });

  final String id;
  final String text;
  final bool fromUser;
  final DateTime timestamp;

  factory SupportMessage.fromJson(Map<String, dynamic> json) {
    return SupportMessage(
      id: (json['id'] ?? DateTime.now().microsecondsSinceEpoch).toString(),
      text: (json['text'] ?? json['message'] ?? '').toString(),
      fromUser: json['sender'] == 'user' || json['from_user'] == true,
      timestamp: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
    );
  }
}

class SupportFaqItem {
  const SupportFaqItem({required this.question, required this.answer});

  final String question;
  final String answer;
}

const List<SupportFaqItem> supportFaqItems = [
  SupportFaqItem(
    question: 'Kenapa rekaman wajib 1080p landscape dan 30/60 FPS konstan?',
    answer:
        'Model computer vision Pilot 1618 membutuhkan resolusi Full HD horizontal dan frame rate stabil agar gerakan tangan serta alat kerja dapat dianotasi secara akurat.',
  ),
  SupportFaqItem(
    question: 'Bagaimana jika cek IMU gagal sebelum membuka kamera?',
    answer:
        'Pastikan ponsel berada di permukaan datar sejenak, tutup aplikasi lain yang memakai sensor gerak, lalu tekan Cek ulang IMU pada halaman brief.',
  ),
  SupportFaqItem(
    question: 'Mengapa kedua tangan harus selalu terlihat di bingkai?',
    answer:
        'Dataset egosentris menilai interaksi tangan dengan objek. Jika salah satu tangan keluar bingkai terlalu lama, klip berisiko ditolak saat QC.',
  ),
  SupportFaqItem(
    question: 'Kapan rekaman yang disetujui masuk ke ringkasan produksi?',
    answer:
        'Setelah upload terenkripsi selesai dan lolos verifikasi teknis serta tinjauan server, jam produksi dan jam disetujui otomatis diperbarui di Beranda.',
  ),
];

class SupportRepository {
  static const String _apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api',
  );

  static final List<SupportMessage> _localMessages = [
    SupportMessage(
      id: 'welcome-1',
      text:
          'Halo! Ada yang bisa kami bantu terkait tugas, sensor IMU, atau QC rekaman?',
      fromUser: false,
      timestamp: DateTime.now(),
    ),
  ];

  static List<SupportMessage> get currentMessages =>
      List.unmodifiable(_localMessages);

  static Future<List<SupportMessage>> fetchMessages({Dio? client}) async {
    if (kIsWeb && client == null) return currentMessages;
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
      final res = await dio.get<dynamic>('/mobile/support/messages');
      final list = res.data is Map ? (res.data as Map)['data'] : res.data;
      if (list is List && list.isNotEmpty) {
        _localMessages
          ..clear()
          ..addAll(
            list
                .whereType<Map>()
                .map((e) => SupportMessage.fromJson(Map<String, dynamic>.from(e))),
          );
      }
    } catch (_) {
      // Offline or test environment: keep local conversation history.
    }
    return currentMessages;
  }

  static Future<List<SupportMessage>> sendMessage(
    String text, {
    Dio? client,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return currentMessages;

    _localMessages.add(
      SupportMessage(
        id: 'user-${DateTime.now().microsecondsSinceEpoch}',
        text: trimmed,
        fromUser: true,
        timestamp: DateTime.now(),
      ),
    );

    String? serverReply;
    if (!kIsWeb || client != null) {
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
        final res = await dio.post<dynamic>(
          '/mobile/support/messages',
          data: {'message': trimmed},
        );
        final data = res.data;
        if (data is Map) {
          serverReply = (data['reply'] ??
                  (data['data'] is Map ? data['data']['reply'] : null))
              ?.toString();
        }
      } catch (_) {
        // Offline or test environment: use contextual KameraKita support reply.
      }
    }

    _localMessages.add(
      SupportMessage(
        id: 'bot-${DateTime.now().microsecondsSinceEpoch}',
        text: serverReply ?? _contextualReply(trimmed),
        fromUser: false,
        timestamp: DateTime.now(),
      ),
    );
    return currentMessages;
  }

  static String _contextualReply(String input) {
    final lower = input.toLowerCase();
    if (lower.contains('imu') || lower.contains('sensor')) {
      return 'Untuk kendala IMU, letakkan ponsel stabil selama 2 detik lalu tekan "Cek ulang IMU". Pastikan izin sensor gerak aktif.';
    }
    if (lower.contains('upload') || lower.contains('unggah')) {
      return 'Klip yang lolos QC lokal dapat diunggah melalui tab Riwayat atau Portal Admin Pilot 1618 saat koneksi stabil.';
    }
    if (lower.contains('qc') || lower.contains('tolak')) {
      return 'Pastikan orientasi landscape 1080p, FPS konstan, kedua tangan terlihat, dan tidak ada wajah atau anak di bawah 18 tahun.';
    }
    return 'Terima kasih! Pesan Anda sudah dicatat oleh tim Support KameraKita AI. Anda juga dapat memeriksa panduan cepat di tab Pusat bantuan.';
  }
}

class SupportChatScreen extends StatefulWidget {
  const SupportChatScreen({super.key});

  @override
  State<SupportChatScreen> createState() => _SupportChatScreenState();
}

class _SupportChatScreenState extends State<SupportChatScreen> {
  int _tab = 0; // 0 = Percakapan, 1 = Pusat bantuan
  final TextEditingController _msgController = TextEditingController();
  final TextEditingController _faqSearchController = TextEditingController();
  List<SupportMessage> _messages = SupportRepository.currentMessages;
  String _faqQuery = '';
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    SupportRepository.fetchMessages().then((list) {
      if (!mounted) return;
      setState(() => _messages = list);
    });
  }

  @override
  void dispose() {
    _msgController.dispose();
    _faqSearchController.dispose();
    super.dispose();
  }

  Future<void> _handleSend([String? preset]) async {
    final text = preset ?? _msgController.text;
    if (text.trim().isEmpty || _sending) return;
    if (preset == null) _msgController.clear();
    setState(() => _sending = true);
    final updated = await SupportRepository.sendMessage(text);
    if (!mounted) return;
    setState(() {
      _messages = updated;
      _sending = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(
        children: [
          // KameraKita-themed Support Hero Header matching 003_IMG_0010.PNG
          Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF0F2E52), Color(0xFF0369A1)],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _HeaderTabButton(
                                    icon: Icons.forum_rounded,
                                    label: 'Percakapan',
                                    selected: _tab == 0,
                                    onTap: () => setState(() => _tab = 0),
                                  ),
                                ),
                                Expanded(
                                  child: _HeaderTabButton(
                                    icon: Icons.search_rounded,
                                    label: 'Pusat bantuan',
                                    selected: _tab == 1,
                                    onTap: () => setState(() => _tab = 1),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Tutup',
                          icon: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Overlapping team avatars + support badge
                    SizedBox(
                      height: 44,
                      width: 146,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Positioned(
                            left: 0,
                            child: _AvatarBadge(
                              icon: Icons.person_rounded,
                              bg: Colors.white,
                              fg: brandMuted,
                            ),
                          ),
                          Positioned(
                            left: 34,
                            child: _AvatarBadge(
                              icon: Icons.person_rounded,
                              bg: Colors.white,
                              fg: brandMuted,
                            ),
                          ),
                          Positioned(
                            left: 68,
                            child: _AvatarBadge(
                              icon: Icons.person_rounded,
                              bg: Colors.white,
                              fg: brandMuted,
                            ),
                          ),
                          Positioned(
                            left: 102,
                            child: _AvatarBadge(
                              icon: Icons.chat_bubble_rounded,
                              bg: brandSky,
                              fg: brandBlue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Ada Pertanyaan? Bicara dengan kami!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Color(0xFF4ADE80),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'Support KameraKita AI sedang online',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: Colors.white.withValues(alpha: 0.9),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Body: Chat or Help Center
          Expanded(
            child: _tab == 0 ? _buildChatBody() : _buildHelpCenterBody(),
          ),
        ],
      ),
    );
  }

  Widget _buildChatBody() {
    return SafeArea(
      top: false,
      child: Column(
        children: [
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              itemCount: _messages.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final msg = _messages[index];
                if (msg.fromUser) {
                  return Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 280),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: brandDeepBlue,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Text(
                        msg.text,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          height: 1.35,
                        ),
                      ),
                    ),
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: const BoxDecoration(
                        color: brandSky,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.chat_bubble_rounded,
                        size: 16,
                        color: brandBlue,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: brandBlue,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          msg.text,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),

          // Quick topic chips
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final topic in const [
                  'Kendala sensor IMU',
                  'Status QC klip',
                  'Cara upload video',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ActionChip(
                      label: Text(
                        topic,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: brandDeepBlue,
                        ),
                      ),
                      backgroundColor: brandSky,
                      side: BorderSide.none,
                      onPressed: () => _handleSend(topic),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // Message composer
          Container(
            padding: const EdgeInsets.fromLTRB(16, 8, 12, 12),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: brandLine)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgController,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _handleSend(),
                    decoration: const InputDecoration(
                      hintText: 'Tulis pesan Anda...',
                      hintStyle: TextStyle(color: brandMuted, fontSize: 14),
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Kirim pesan',
                  onPressed: _sending ? null : () => _handleSend(),
                  icon: Icon(
                    Icons.send_rounded,
                    color: _sending ? brandMuted : brandBlue,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpCenterBody() {
    final q = _faqQuery.trim().toLowerCase();
    final items = supportFaqItems.where((item) {
      if (q.isEmpty) return true;
      return item.question.toLowerCase().contains(q) ||
          item.answer.toLowerCase().contains(q);
    }).toList();

    return SafeArea(
      top: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          TextField(
            controller: _faqSearchController,
            onChanged: (v) => setState(() => _faqQuery = v),
            decoration: InputDecoration(
              hintText: 'Cari panduan & FAQ...',
              prefixIcon: const Icon(Icons.search_rounded, color: brandMuted),
              filled: true,
              fillColor: brandSurfaceSoft,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          for (final faq in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: brandSurfaceSoft,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: brandLine),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      faq.question,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: brandInk,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      faq.answer,
                      style: const TextStyle(
                        fontSize: 13,
                        color: brandMuted,
                        height: 1.4,
                      ),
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

class _HeaderTabButton extends StatelessWidget {
  const _HeaderTabButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Colors.white.withValues(alpha: 0.22) : Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: Colors.white),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarBadge extends StatelessWidget {
  const _AvatarBadge({
    required this.icon,
    required this.bg,
    required this.fg,
  });

  final IconData icon;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
      ),
      child: Icon(icon, size: 22, color: fg),
    );
  }
}
