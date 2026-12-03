import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../design/app_theme.dart';

/// Hình minh hoạ intro vẽ bằng code: không cần ảnh, nét sắc ở mọi màn hình.

// Toạ độ điểm trên khung minh hoạ (0..1).
const _pins = [
  Offset(0.22, 0.30),
  Offset(0.70, 0.22),
  Offset(0.80, 0.55),
  Offset(0.55, 0.78),
  Offset(0.22, 0.70),
];
const _depot = Offset(0.46, 0.48);

class MapArt extends StatelessWidget {
  const MapArt({super.key});

  @override
  Widget build(BuildContext context) => _Frame(
    builder: (size) => [
      for (var i = 0; i < _pins.length; i++)
        _at(size, _pins[i], _Pin(label: '${i + 1}'))
            .animate(delay: (120 * i).ms)
            .scale(duration: 400.ms, curve: Curves.easeOutBack)
            .fadeIn(),
      _at(size, _depot, const _Depot()),
      Positioned(
        left: 16,
        bottom: 16,
        child: const _Chip(
          icon: Icons.inventory_2_rounded,
          color: AppColors.brand,
          title: '12 đơn hôm nay',
          sub: 'COD 5.350.000đ',
        ).animate(delay: 650.ms).fadeIn().slideY(begin: 0.3),
      ),
    ],
  );
}

class RouteArt extends StatelessWidget {
  const RouteArt({super.key});

  @override
  Widget build(BuildContext context) => _Frame(
    route: true,
    builder: (size) => [
      for (var i = 0; i < _pins.length; i++)
        _at(size, _pins[i], _Pin(label: '${i + 1}', active: i == 0)),
      _at(size, _depot, const _Depot()),
      Positioned(
        right: 14,
        top: 14,
        child: const _Chip(
          icon: Icons.trending_down_rounded,
          color: AppColors.success,
          title: '−52% quãng đường',
          sub: 'so với đi lần lượt',
        ).animate(delay: 500.ms).fadeIn().slideX(begin: 0.2),
      ),
      Positioned(
        left: 14,
        bottom: 14,
        child: const _Chip(
          icon: Icons.schedule_rounded,
          color: AppColors.accent,
          title: 'Về kho 11:16',
          sub: '34,5 km · 1h42',
        ).animate(delay: 750.ms).fadeIn().slideX(begin: -0.2),
      ),
    ],
  );
}

class ProofArt extends StatelessWidget {
  const ProofArt({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.brandSoft,
        borderRadius: BorderRadius.circular(32),
      ),
      padding: const EdgeInsets.all(28),
      child: Center(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                boxShadow: AppShadows.card,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.brandSoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.person_rounded,
                          color: AppColors.brand,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Đinh Khánh Linh', style: text.titleSmall),
                          Text('9 Trung Kính', style: text.bodySmall),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Container(
                    height: 72,
                    width: 200,
                    decoration: BoxDecoration(
                      color: AppColors.bg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child:
                        CustomPaint(
                              size: const Size(200, 72),
                              painter: _SignaturePainter(),
                            )
                            .animate(delay: 300.ms)
                            .custom(
                              duration: 900.ms,
                              builder: (_, v, child) => ClipRect(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  widthFactor: v,
                                  child: child,
                                ),
                              ),
                            ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: 200,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      'Đã giao thành công',
                      style: text.labelLarge?.copyWith(color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              right: -18,
              top: -18,
              child:
                  Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.success,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: AppShadows.soft,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 30,
                        ),
                      )
                      .animate(delay: 1100.ms)
                      .scale(duration: 400.ms, curve: Curves.easeOutBack),
            ),
            Positioned(
              left: -22,
              bottom: 40,
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.accent,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: AppShadows.soft,
                ),
                child: const Icon(
                  Icons.photo_camera_rounded,
                  color: Colors.white,
                ),
              ).animate(delay: 200.ms).fadeIn().slideX(begin: -0.4),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------- Thành phần chung ----------------

class _Frame extends StatelessWidget {
  const _Frame({required this.builder, this.route = false});
  final List<Widget> Function(Size size) builder;
  final bool route;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(32),
    child: LayoutBuilder(
      builder: (context, c) {
        final size = c.biggest;
        return Stack(
          children: [
            Positioned.fill(child: CustomPaint(painter: _MapPainter())),
            if (route)
              Positioned.fill(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 1400),
                  curve: Curves.easeInOutCubic,
                  builder: (_, v, _) =>
                      CustomPaint(painter: _RoutePainter(progress: v)),
                ),
              ),
            ...builder(size),
          ],
        );
      },
    ),
  );
}

Widget _at(Size size, Offset p, Widget child) => Positioned(
  left: p.dx * size.width - 18,
  top: p.dy * size.height - 18,
  width: 36,
  height: 36,
  child: child,
);

class _Pin extends StatelessWidget {
  const _Pin({required this.label, this.active = false});
  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: active ? AppColors.accent : AppColors.brand,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: AppShadows.soft,
    ),
    alignment: Alignment.center,
    child: Text(
      label,
      style: const TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w700,
        fontSize: 13,
      ),
    ),
  );
}

class _Depot extends StatelessWidget {
  const _Depot();

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(11),
      border: Border.all(color: Colors.white, width: 3),
      boxShadow: AppShadows.soft,
    ),
    child: const Icon(Icons.warehouse_rounded, color: Colors.white, size: 16),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.icon,
    required this.color,
    required this.title,
    required this.sub,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: text.labelLarge),
              Text(sub, style: text.bodySmall?.copyWith(fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }
}

/// Nền bản đồ cách điệu: mảng màu + đường phố.
class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFEFF3FA));
    // Công viên, hồ.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          s.width * 0.58,
          s.height * 0.62,
          s.width * 0.5,
          s.height * 0.5,
        ),
        const Radius.circular(40),
      ),
      Paint()..color = const Color(0xFFDDF3E6),
    );
    canvas.drawOval(
      Rect.fromLTWH(
        -s.width * 0.1,
        -s.height * 0.08,
        s.width * 0.42,
        s.height * 0.26,
      ),
      Paint()..color = const Color(0xFFD6E6FB),
    );
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final minor = Paint()
      ..color = Colors.white
      ..strokeWidth = 6
      ..style = PaintingStyle.stroke;
    canvas
      ..drawLine(
        Offset(0, s.height * 0.42),
        Offset(s.width, s.height * 0.36),
        road,
      )
      ..drawLine(
        Offset(s.width * 0.36, 0),
        Offset(s.width * 0.42, s.height),
        road,
      );
    final curve = Path()
      ..moveTo(0, s.height * 0.86)
      ..quadraticBezierTo(
        s.width * 0.5,
        s.height * 0.6,
        s.width,
        s.height * 0.9,
      );
    canvas.drawPath(curve, road);
    for (var i = 1; i < 6; i++) {
      final x = s.width * i / 6;
      canvas.drawLine(Offset(x + 10, 0), Offset(x - 10, s.height), minor);
      final y = s.height * i / 6;
      canvas.drawLine(Offset(0, y - 6), Offset(s.width, y + 6), minor);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Đường tuyến nối kho → các điểm → kho, vẽ dần theo [progress].
class _RoutePainter extends CustomPainter {
  _RoutePainter({required this.progress});
  final double progress;

  @override
  void paint(Canvas canvas, Size s) {
    Offset p(Offset o) => Offset(o.dx * s.width, o.dy * s.height);
    final stops = [_depot, ..._pins, _depot].map(p).toList();
    final path = Path()..moveTo(stops.first.dx, stops.first.dy);
    for (var i = 1; i < stops.length; i++) {
      final a = stops[i - 1], b = stops[i];
      final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
      final ctrl = mid + Offset(b.dy - a.dy, a.dx - b.dx) * 0.18;
      path.quadraticBezierTo(ctrl.dx, ctrl.dy, b.dx, b.dy);
    }
    final metric = path.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * progress);
    canvas
      ..drawPath(
        drawn,
        Paint()
          ..color = Colors.white
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      )
      ..drawPath(
        drawn,
        Paint()
          ..color = AppColors.brand
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke,
      );
  }

  @override
  bool shouldRepaint(_RoutePainter old) => old.progress != progress;
}

class _SignaturePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()
      ..moveTo(s.width * 0.08, s.height * 0.65)
      ..cubicTo(
        s.width * 0.18,
        s.height * 0.1,
        s.width * 0.25,
        s.height * 0.95,
        s.width * 0.34,
        s.height * 0.45,
      )
      ..cubicTo(
        s.width * 0.42,
        s.height * 0.05,
        s.width * 0.48,
        s.height * 0.9,
        s.width * 0.58,
        s.height * 0.5,
      )
      ..cubicTo(
        s.width * 0.66,
        s.height * 0.2,
        s.width * 0.72,
        s.height * 0.75,
        s.width * 0.92,
        s.height * 0.35,
      );
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.ink
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
