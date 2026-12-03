import 'package:flutter/material.dart';

import 'capture_theme.dart';
import 'language_settings.dart';
import 'task_catalog.dart';

class TaskDetailScreen extends StatefulWidget {
  const TaskDetailScreen({
    super.key,
    required this.task,
    required this.onStartRecord,
  });

  final TaskDefinition task;
  final VoidCallback onStartRecord;

  @override
  State<TaskDetailScreen> createState() => _TaskDetailScreenState();
}

class _TaskDetailScreenState extends State<TaskDetailScreen> {
  void _pickLanguage() {
    showLanguagePickerSheet(context);
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                // Top Bar: Back circle + Country/Language pill
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: brandSurfaceSoft,
                          border: Border.all(
                            color: brandLine.withValues(alpha: 0.8),
                          ),
                        ),
                        child: IconButton(
                          tooltip: 'Kembali',
                          icon: const Icon(
                            Icons.arrow_back_rounded,
                            color: brandInk,
                          ),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ),
                      Material(
                        color: brandSurfaceSoft,
                        borderRadius: BorderRadius.circular(999),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _pickLanguage,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: ValueListenableBuilder<AppLanguage>(
                              valueListenable: appLanguageNotifier,
                              builder: (context, lang, _) => Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    lang.flag,
                                    style: const TextStyle(fontSize: 15),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    lang.shortCode,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: brandInk,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    size: 18,
                                    color: brandMuted,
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

                // Scrollable Task Detail Body
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                    children: [
                      // Video Preview Banner (from Dashboard URL or KameraKita preview)
                      Container(
                        height: 168,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          gradient: const LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [brandDeepBlue, Color(0xFF075985)],
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  task.videoPreviewUrl != null
                                      ? Icons.play_circle_filled_rounded
                                      : Icons.videocam_off_outlined,
                                  size: 46,
                                  color: Colors.white.withValues(alpha: 0.45),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  task.videoPreviewUrl != null
                                      ? 'Pratinjau video tugas tersedia'
                                      : task.category,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.72),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Task Title & Estimated Time
                      Text(
                        task.taskName,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontSize: 25, height: 1.2),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${task.estimatedMinutes} mnt',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: brandInk,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Perkiraan waktu',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: brandMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 22),

                      // Langkah Pill Header
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: brandSurfaceSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.description_rounded,
                              size: 18,
                              color: brandDeepBlue,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Langkah',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: brandInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final (i, step) in task.steps.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10, left: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 24,
                                child: Text(
                                  '${i + 1}.',
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: brandMuted,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  step,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    height: 1.4,
                                    color: brandInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 14),

                      // Jangan Lakukan Amber Pill Header
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Row(
                          children: [
                            Icon(
                              Icons.warning_rounded,
                              size: 18,
                              color: brandInk,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Jangan lakukan',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: brandInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final dont in task.donts)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10, left: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(top: 6, right: 10),
                                child: CircleAvatar(
                                  radius: 3,
                                  backgroundColor: brandDeepBlue,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  dont,
                                  style: const TextStyle(
                                    fontSize: 14.5,
                                    height: 1.4,
                                    color: brandInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                // Sticky Bottom CTA
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: brandDeepBlue,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(double.infinity, 54),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: widget.onStartRecord,
                      icon: const Icon(Icons.videocam_rounded),
                      label: const Text(
                        'Mulai Rekam',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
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
