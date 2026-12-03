import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../design/app_theme.dart';
import '../delivery/delivery_map_page.dart';
import 'onboarding_art.dart';
import 'splash_page.dart';

class _Slide {
  const _Slide(this.title, this.body, this.art);
  final String title;
  final String body;
  final Widget art;
}

const _slides = [
  _Slide(
    'Mọi đơn hàng\ntrên một bản đồ',
    'Xem ngay hôm nay cần giao những đâu, đơn nào thu tiền, đơn nào hẹn giờ.',
    MapArt(),
  ),
  _Slide(
    'Tuyến ngắn nhất\nchỉ với một chạm',
    'Tự sắp thứ tự ghé theo đường thật, biết trước giờ tới từng khách và giờ về kho.',
    RouteArt(),
  ),
  _Slide(
    'Giao gọn,\ncó bằng chứng',
    'Tới nơi là app tự nhắc. Chụp ảnh, khách ký tên — xong một đơn trong vài giây.',
    ProofArt(),
  ),
];

/// Giới thiệu app — chỉ hiện ở lần mở đầu tiên.
class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final _pager = PageController();
  int _index = 0;

  bool get _isLast => _index == _slides.length - 1;

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(onboardingDoneKey, true);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(fadeRoute(const DeliveryMapPage()));
  }

  void _next() => _isLast
      ? _finish()
      : _pager.nextPage(
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutCubic,
        );

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 12, 0),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: Image.asset('assets/brand/icon.png', width: 32),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'GoRoute',
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    AnimatedOpacity(
                      opacity: _isLast ? 0 : 1,
                      duration: const Duration(milliseconds: 200),
                      child: TextButton(
                        onPressed: _isLast ? null : _finish,
                        child: const Text(
                          'Bỏ qua',
                          style: TextStyle(color: AppColors.muted),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pager,
                  itemCount: _slides.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (context, i) {
                    final s = _slides[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 16),
                          Expanded(
                            child: Center(
                              child: AspectRatio(aspectRatio: 1, child: s.art),
                            ),
                          ),
                          const SizedBox(height: 28),
                          Text(
                                s.title,
                                style: text.headlineMedium?.copyWith(
                                  height: 1.2,
                                ),
                              )
                              .animate(key: ValueKey('t$i'))
                              .fadeIn(duration: 350.ms)
                              .slideY(begin: 0.2),
                          const SizedBox(height: 12),
                          Text(
                                s.body,
                                style: text.bodyLarge?.copyWith(
                                  color: AppColors.muted,
                                  height: 1.5,
                                ),
                              )
                              .animate(key: ValueKey('b$i'), delay: 80.ms)
                              .fadeIn(duration: 350.ms)
                              .slideY(begin: 0.2),
                          const SizedBox(height: 12),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(28, 8, 28, 20),
                child: Row(
                  children: [
                    for (var i = 0; i < _slides.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        margin: const EdgeInsets.only(right: 6),
                        width: i == _index ? 26 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: i == _index ? AppColors.brand : AppColors.line,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    const Spacer(),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 250),
                      curve: Curves.easeOut,
                      child: FilledButton(
                        onPressed: _next,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(56, 56),
                          padding: EdgeInsets.symmetric(
                            horizontal: _isLast ? 28 : 0,
                          ),
                          shape: _isLast
                              ? RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                )
                              : const CircleBorder(),
                        ),
                        child: _isLast
                            ? const Text('Bắt đầu ngay')
                            : const Icon(Icons.arrow_forward_rounded),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
