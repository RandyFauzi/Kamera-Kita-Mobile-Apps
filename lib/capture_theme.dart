import 'package:flutter/material.dart';

import 'clear_glass.dart';

const brandBlue = Color(0xFF0369A1);
const brandDeepBlue = Color(0xFF0F2E52);
const brandInk = Color(0xFF0F172A);
const brandMuted = Color(0xFF475569);
const brandLine = Color(0xFFE2E8F0);
const brandSky = Color(0xFFE0F2FE);
const brandSurfaceSoft = Color(0xFFF1F5F9);

class KameraKitaBrandTitle extends StatelessWidget {
  const KameraKitaBrandTitle({super.key, this.section});

  final String? section;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset(
            'assets/kamerakita-mark.png',
            width: 34,
            height: 34,
            excludeFromSemantics: true,
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: Text.rich(
            TextSpan(
              text: 'KameraKita',
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 18,
                letterSpacing: -0.3,
              ),
              children: [
                const TextSpan(
                  text: ' AI',
                  style: TextStyle(color: brandBlue),
                ),
                if (section != null)
                  TextSpan(
                    text: ' · $section',
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: brandMuted,
                      fontSize: 15,
                    ),
                  ),
              ],
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class CircleHeaderButton extends StatelessWidget {
  const CircleHeaderButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Tooltip(
        message: tooltip,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white,
            border: Border.all(color: brandLine.withValues(alpha: 0.8)),
            boxShadow: [
              BoxShadow(
                color: brandInk.withValues(alpha: 0.06),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox(
                width: 40,
                height: 40,
                child: Icon(icon, size: 20, color: brandInk),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

ThemeData cameraTheme() {
  final base = ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: brandBlue).copyWith(
      primary: brandBlue,
      onPrimary: Colors.white,
      surface: Colors.white,
      onSurface: brandInk,
      onSurfaceVariant: brandMuted,
      secondaryContainer: brandSky,
      onSecondaryContainer: brandBlue,
      outlineVariant: brandLine,
    ),
    scaffoldBackgroundColor: const Color(0xFFF8FAFC),
  );
  final border = OutlineInputBorder(borderRadius: BorderRadius.circular(14));
  return base.copyWith(
    textTheme: base.textTheme
        .copyWith(
          headlineMedium: const TextStyle(
            fontSize: 28,
            height: 1.15,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
          headlineSmall: const TextStyle(
            fontSize: 22,
            height: 1.2,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
          titleLarge: const TextStyle(
            fontSize: 20,
            height: 1.25,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: const TextStyle(
            fontSize: 16,
            height: 1.35,
            fontWeight: FontWeight.w700,
          ),
        )
        .apply(bodyColor: brandInk, displayColor: brandInk),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: brandInk,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.white,
      indicatorColor: brandSky,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: Colors.white,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: const BorderSide(color: brandLine),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border.copyWith(
        borderSide: const BorderSide(color: Color(0xFF94A3B8)),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );
}

class CaptureProgress extends StatelessWidget {
  const CaptureProgress({super.key, required this.step});
  final int step;
  static const labels = ['Tugas', 'Metadata', 'Persiapan'];

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: 'Langkah ${step + 1} dari ${labels.length}. ${labels[step]}',
      excludeSemantics: true,
      child: Row(
        children: [
          for (final (index, label) in labels.indexed)
            Expanded(
              child: Padding(
                padding: EdgeInsetsDirectional.only(
                  end: index == labels.length - 1 ? 0 : 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: index <= step
                            ? colors.primary
                            : colors.outlineVariant,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const SizedBox(width: double.infinity, height: 4),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      style: TextStyle(
                        color: index == step
                            ? colors.primary
                            : colors.onSurfaceVariant,
                        fontWeight: index == step
                            ? FontWeight.w700
                            : FontWeight.w500,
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
