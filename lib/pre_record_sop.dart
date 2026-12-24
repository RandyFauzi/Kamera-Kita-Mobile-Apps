import 'package:flutter/material.dart';

import 'capture_theme.dart';
import 'task_catalog.dart';

class PreRecordConfig {
  const PreRecordConfig({
    required this.autoStart,
    required this.autoStop,
    required this.durationMinutes,
    required this.skipMistakesReminder,
  });

  final bool autoStart;
  final bool autoStop;
  final int durationMinutes;
  final bool skipMistakesReminder;
}

class PreRecordSopFlow extends StatefulWidget {
  const PreRecordSopFlow({
    super.key,
    required this.task,
    this.skipWizardSlides = false,
  });

  final TaskDefinition task;
  final bool skipWizardSlides;

  @override
  State<PreRecordSopFlow> createState() => _PreRecordSopFlowState();
}

class _PreRecordSopFlowState extends State<PreRecordSopFlow> {
  late int _step = widget.skipWizardSlides ? 3 : 0; // 0..2 = 3 illustrated SOP steps, 3 = common mistakes + duration
  late bool _dontShowAgain = widget.skipWizardSlides;
  bool _autoStart = true;
  bool _autoStop = true;
  late int _selectedMinutes = widget.task.maxDurationMinutes;

  void _back() {
    if (_step > 0 && !(widget.skipWizardSlides && _step == 3)) {
      setState(() => _step--);
    } else {
      Navigator.pop(context);
    }
  }

  void _next() {
    if (_step < 3) {
      setState(() => _step++);
    } else {
      Navigator.pop(
        context,
        PreRecordConfig(
          autoStart: _autoStart,
          autoStop: _autoStop,
          durationMinutes: _selectedMinutes,
          skipMistakesReminder: _dontShowAgain,
        ),
      );
    }
  }

  void _pickDuration() {
    final maxM = widget.task.maxDurationMinutes;
    final options = <int>{
      5,
      10,
      15,
      20,
      if (maxM > 20) 30,
      maxM,
    }.where((m) => m <= maxM).toList()
      ..sort();

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Pilih batas durasi rekaman',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: brandInk,
                    ),
                  ),
                ),
              ),
              for (final m in options)
                ListTile(
                  leading: Icon(
                    Icons.timer_outlined,
                    color: _selectedMinutes == m ? brandBlue : brandMuted,
                  ),
                  title: Text(
                    '$m menit',
                    style: TextStyle(
                      fontWeight: _selectedMinutes == m
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                  trailing: _selectedMinutes == m
                      ? const Icon(Icons.check_circle_rounded, color: brandBlue)
                      : null,
                  onTap: () {
                    setState(() => _selectedMinutes = m);
                    Navigator.pop(ctx);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: _step < 3 ? _buildWizardStep() : _buildChecklistAndSettings(),
          ),
        ),
      ),
    );
  }

  Widget _buildWizardStep() {
    final progress = (_step + 1) / 4.0;
    final (asset, title, body, cta) = switch (_step) {
      0 => (
        'assets/sop_task_focus.png',
        'Hanya lakukan tugas yang Anda pilih',
        'Rekamanmu akan ditolak jika tidak mengerjakan tugas yang kamu pilih.',
        'Saya mengerti',
      ),
      1 => (
        'assets/sop_hands_visible.png',
        'Pastikan kedua tangan terlihat',
        'Ponselmu akan berbunyi bip saat tanganmu keluar dari bingkai. Kembalikan tanganmu ke dalam bingkai saat kamu mendengarnya.',
        'Lanjut',
      ),
      _ => (
        'assets/sop_no_minors.png',
        'Jangan ada siapa pun di bawah 18 tahun di area perekaman',
        'Sebelum mulai, pastikan tidak ada siapa pun yang berusia di bawah 18 tahun di ruangan atau di dekat area perekaman. Jauhkan siapa pun yang berusia di bawah 18 tahun sampai perekaman berhenti.',
        'Saya siap',
      ),
    };

    return Column(
      children: [
        // Top Bar: Back + Progress Bar
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Kembali',
                icon: const Icon(Icons.arrow_back_rounded, color: brandInk),
                onPressed: _back,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: const Color(0xFFE2E8F0),
                    valueColor: const AlwaysStoppedAnimation<Color>(brandBlue),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Team Link Banner
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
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
                    Icons.groups_2_outlined,
                    color: brandBlue,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Di bawah tim: ${widget.task.teamName}',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: brandInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Rekaman Anda ditautkan ke tim ini.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: brandMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        // Center Illustration & Text
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            children: [
              Center(
                child: Image.asset(
                  asset,
                  width: 168,
                  height: 168,
                  fit: BoxFit.contain,
                  excludeFromSemantics: true,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontSize: 24,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                body,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14.5,
                  height: 1.45,
                  color: brandMuted,
                ),
              ),
              if (_step == 0) ...[
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: brandSurfaceSoft,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    children: [
                      const Text(
                        'Tugas yang Anda pilih',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: brandMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.task.taskName,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16.5,
                          fontWeight: FontWeight.w800,
                          color: brandInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),

        // Bottom CTA
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: brandDeepBlue,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 54),
                shape: const StadiumBorder(),
              ),
              onPressed: _next,
              child: Text(
                cta,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChecklistAndSettings() {
    const mistakes = [
      ('Kamera buram', Icons.blur_on_rounded),
      ('Kamera goyang', Icons.vibration_rounded),
      ('Bergerak terlalu cepat', Icons.speed_rounded),
      ('Bergerak terlalu lambat', Icons.hourglass_bottom_rounded),
      ('Tugas palsu', Icons.assignment_late_outlined),
      ('Mengekspos informasi', Icons.privacy_tip_outlined),
    ];

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Kesalahan umum lainnya',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontSize: 22,
                      ),
                    ),
                  ),
                  const Text(
                    '3/3',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: brandMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.48,
                children: [
                  for (final m in mistakes)
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: brandSurfaceSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: brandLine),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 18,
                                height: 18,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFDC2626),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 12,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  m.$1,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFFB91C1C),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Expanded(
                            child: Center(
                              child: Icon(
                                m.$2,
                                size: 34,
                                color: brandDeepBlue.withValues(alpha: 0.65),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              const Text(
                'Jika Anda melakukan kesalahan ini, rekaman Anda mungkin ditolak.',
                style: TextStyle(fontSize: 12.5, color: brandMuted),
              ),
              const SizedBox(height: 6),
              CheckboxListTile(
                value: _dontShowAgain,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text(
                  'Saya mengerti, jangan tampilkan lagi',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                onChanged: (v) => setState(() => _dontShowAgain = v ?? false),
              ),
              const SizedBox(height: 8),

              // "Sebelum Anda mulai" Container
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: brandLine),
                  boxShadow: [
                    BoxShadow(
                      color: brandInk.withValues(alpha: 0.04),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sebelum Anda mulai',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: brandInk,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Amber Warning Card
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFF59E0B)),
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 18,
                                color: Color(0xFFB45309),
                              ),
                              SizedBox(width: 8),
                              Text(
                                'Berdiri saat merekam',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 4),
                          Padding(
                            padding: EdgeInsets.only(left: 26),
                            child: Text(
                              'Rekaman harus dilakukan sambil berdiri. Jangan duduk setelah Anda memulai video.',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                          SizedBox(height: 10),
                          Padding(
                            padding: EdgeInsets.only(left: 26),
                            child: Text(
                              'Kenakan pakaian lengkap',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                          SizedBox(height: 4),
                          Padding(
                            padding: EdgeInsets.only(left: 26),
                            child: Text(
                              'Pastikan Anda mengenakan pakaian lengkap selama seluruh rekaman.',
                              style: TextStyle(
                                fontSize: 12.5,
                                height: 1.4,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Info Box 1
                    _InfoNoteBox(
                      icon: Icons.volume_up_rounded,
                      title: 'Dengarkan peringatan tangan',
                      body:
                          'Ponsel akan berbunyi bip jika kedua tangan tidak terlihat. Kembalikan kedua tangan ke dalam bingkai.',
                    ),
                    const SizedBox(height: 10),

                    // Info Box 2
                    _InfoNoteBox(
                      icon: Icons.check_circle_outline_rounded,
                      title: 'Sebelum Anda menghentikan perekaman',
                      body:
                          'Sebelum mengakhiri klip, tahan tampilan yang jelas dan stabil dari hasil akhir selama 2–3 detik.',
                    ),
                    const SizedBox(height: 12),

                    // Auto-start & Auto-stop toggles
                    Material(
                      type: MaterialType.transparency,
                      child: Column(
                        children: [
                          CheckboxListTile(
                            value: _autoStart,
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: brandDeepBlue,
                            title: const Text(
                              'Mulai-otomatis',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            secondary: IconButton(
                              icon: const Icon(
                                Icons.help_outline_rounded,
                                size: 20,
                                color: brandMuted,
                              ),
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Rekaman otomatis dimulai setelah hitung mundur 3 detik saat posisi landscape.',
                                    ),
                                  ),
                                );
                              },
                            ),
                            onChanged: (v) =>
                                setState(() => _autoStart = v ?? true),
                          ),
                          CheckboxListTile(
                            value: _autoStop,
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                            activeColor: brandDeepBlue,
                            title: const Text(
                              'Berhenti-otomatis',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                            secondary: IconButton(
                              icon: const Icon(
                                Icons.help_outline_rounded,
                                size: 20,
                                color: brandMuted,
                              ),
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Rekaman berhenti otomatis saat mencapai durasi maksimum yang dipilih.',
                                    ),
                                  ),
                                );
                              },
                            ),
                            onChanged: (v) =>
                                setState(() => _autoStop = v ?? true),
                          ),
                        ],
                      ),
                    ),

                    if (_autoStop) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Text(
                            'Berhenti pada',
                            style: TextStyle(
                              fontSize: 13.5,
                              color: brandMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          Material(
                            color: brandSurfaceSoft,
                            borderRadius: BorderRadius.circular(999),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              onTap: _pickDuration,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(color: brandLine),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${_selectedMinutes}m',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: brandInk,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'Maksimum: ${widget.task.maxDurationMinutes}m',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: brandMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),

        // Bottom Bar: Kembali + Mulai
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: Row(
            children: [
              TextButton(
                onPressed: _back,
                child: const Text(
                  'Kembali',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: brandInk,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: brandDeepBlue,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(double.infinity, 54),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: _next,
                  icon: const Icon(Icons.videocam_rounded),
                  label: const Text(
                    'Mulai',
                    style: TextStyle(
                      fontSize: 15.5,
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
  }
}

class _InfoNoteBox extends StatelessWidget {
  const _InfoNoteBox({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F9FF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFBAE6FD)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: brandBlue),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: brandDeepBlue,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: brandDeepBlue,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
