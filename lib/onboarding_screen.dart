import 'package:flutter/material.dart';

import 'auth_screen.dart';
import 'capture_theme.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pageController = PageController();
  int _currentPage = 0;

  static const _slides = <_OnboardingSlideData>[
    _OnboardingSlideData(
      imageAsset: 'assets/figma/onboarding_1.png',
      badgeIcon: Icons.monetization_on_rounded,
      title: 'Welcome to KameraKita',
      subtitle: 'Aktivitas sehari-hari bisa jadi peluang',
      primaryLabel: 'Daftar',
    ),
    _OnboardingSlideData(
      imageAsset: 'assets/figma/onboarding_2.png',
      badgeIcon: Icons.videocam_rounded,
      title: 'Rekam aktivitas dan bantu AI belajar!',
      subtitle: 'Ikuti panduannya dan mulai merekam.',
      primaryLabel: 'Daftar',
    ),
    _OnboardingSlideData(
      imageAsset: 'assets/figma/onboarding_3.png',
      badgeIcon: Icons.monetization_on_rounded,
      title: 'Aktivitas harian jadi penghasilan!',
      subtitle: 'Siapkan HP-mu dan mulai berkontribusi.',
      primaryLabel: 'Daftar',
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _openAuth({required bool usePasswordMode}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AuthScreen(initialUsePasswordMode: usePasswordMode),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_currentPage];
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFE7F2FF),
              Color(0xFFF6FAFF),
              Colors.white,
            ],
            stops: [0.0, 0.45, 0.85],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.asset(
                          'assets/kamerakita-mark.png',
                          width: 32,
                          height: 32,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'KameraKita ',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: brandInk,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const Text(
                        'AI',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: brandBlue,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _slides.length,
                      onPageChanged: (idx) => setState(() => _currentPage = idx),
                      itemBuilder: (context, index) {
                        final item = _slides[index];
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Image.asset(
                                  item.imageAsset,
                                  fit: BoxFit.contain,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: brandSky,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  item.badgeIcon,
                                  size: 18,
                                  color: brandBlue,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                item.title,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: brandInk,
                                  height: 1.25,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                item.subtitle,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: brandMuted,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _slides.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          width: i == _currentPage ? 20 : 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == _currentPage
                                ? brandBlue
                                : brandBlue.withValues(alpha: 0.25),
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: () => _openAuth(usePasswordMode: false),
                        style: FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        child: Text(
                          slide.primaryLabel,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'Sudah punya akun? ',
                        style: TextStyle(fontSize: 13, color: brandMuted),
                      ),
                      GestureDetector(
                        onTap: () => _openAuth(usePasswordMode: true),
                        child: const Text(
                          'Masuk sekarang',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: brandBlue,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingSlideData {
  const _OnboardingSlideData({
    required this.imageAsset,
    required this.badgeIcon,
    required this.title,
    required this.subtitle,
    required this.primaryLabel,
  });

  final String imageAsset;
  final IconData badgeIcon;
  final String title;
  final String subtitle;
  final String primaryLabel;
}
