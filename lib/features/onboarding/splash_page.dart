import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../design/app_theme.dart';
import '../delivery/delivery_map_page.dart';
import 'onboarding_page.dart';

const onboardingDoneKey = 'onboarding_done';

/// Splash có hiệu ứng, nối tiếp splash gốc (cùng màu nền + logo) nên không bị giật.
class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> {
  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    final results = await Future.wait([
      SharedPreferences.getInstance(),
      Future<void>.delayed(const Duration(milliseconds: 1900)),
    ]);
    final prefs = results[0] as SharedPreferences;
    if (!mounted) return;
    final done = prefs.getBool(onboardingDoneKey) ?? false;
    Navigator.of(context).pushReplacement(
      fadeRoute(done ? const DeliveryMapPage() : const OnboardingPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.brandDark,
        body: Container(
          decoration: const BoxDecoration(gradient: AppColors.brandGradient),
          child: Stack(
            children: [
              // Vòng tròn trang trí.
              Positioned(top: -120, right: -100, child: _Ring(size: 320)),
              Positioned(bottom: -160, left: -120, child: _Ring(size: 380)),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset('assets/brand/splash_logo.png', width: 132)
                        .animate()
                        .scale(
                          begin: const Offset(0.7, 0.7),
                          duration: 650.ms,
                          curve: Curves.easeOutBack,
                        )
                        .fadeIn(duration: 300.ms),
                    const SizedBox(height: 20),
                    Text(
                          'GoRoute',
                          style: text.headlineMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        )
                        .animate(delay: 250.ms)
                        .fadeIn(duration: 400.ms)
                        .slideY(begin: 0.4, curve: Curves.easeOut),
                    const SizedBox(height: 6),
                    Text(
                          'Giao nhanh hơn, mỗi ngày',
                          style: text.bodyLarge?.copyWith(
                            color: Colors.white.withValues(alpha: 0.75),
                          ),
                        )
                        .animate(delay: 450.ms)
                        .fadeIn(duration: 400.ms)
                        .slideY(begin: 0.4, curve: Curves.easeOut),
                  ],
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 64,
                child: Center(
                  child: SizedBox(
                    width: 120,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        minHeight: 4,
                        backgroundColor: Colors.white.withValues(alpha: 0.15),
                        valueColor: const AlwaysStoppedAnimation(
                          AppColors.accent,
                        ),
                      ),
                    ),
                  ),
                ).animate(delay: 700.ms).fadeIn(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: Colors.white.withValues(alpha: 0.08),
        width: 40,
      ),
    ),
  );
}

Route<T> fadeRoute<T>(Widget page) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 450),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, a, _, child) => FadeTransition(
    opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
    child: child,
  ),
);
