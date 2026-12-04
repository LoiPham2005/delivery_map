import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/app_theme.dart';
import '../models/order.dart';

/// Kích thước khung ghim (đặt `Marker(alignment: Alignment.topCenter)` để mũi ghim chạm điểm).
const pinSize = Size(40, 50);

/// Ghim đơn kiểu Google Maps: đầu tròn có số thứ tự + đuôi nhọn.
class OrderPin extends StatelessWidget {
  const OrderPin({
    required this.order,
    required this.label,
    this.selected = false,
    this.next = false,
    super.key,
  });

  final Order order;

  /// Số thứ tự giao — không vẽ lên ghim nữa (đã có biểu tượng), giữ để đọc cho
  /// trình đọc màn hình.
  final String label;
  final bool selected;
  final bool next;

  @override
  Widget build(BuildContext context) {
    final color = switch (order.status) {
      OrderStatus.delivered => AppColors.success,
      OrderStatus.failed => AppColors.danger,
      OrderStatus.pending => next ? AppColors.accent : AppColors.brand,
    };
    // Đơn chờ giao: biểu tượng gói hàng (thứ tự giao xem ở thẻ / danh sách).
    final icon = switch (order.status) {
      OrderStatus.delivered => Icons.check_rounded,
      OrderStatus.failed => Icons.close_rounded,
      OrderStatus.pending => Icons.inventory_2_rounded,
    };
    final dim = !order.isPending && !selected;
    return Semantics(
      label: 'Điểm giao $label',
      child: AnimatedScale(
        scale: selected ? 1.25 : 1,
        alignment: Alignment.bottomCenter,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutBack,
        child: Opacity(
          opacity: dim ? 0.75 : 1,
          child: CustomPaint(
            painter: _PinPainter(color),
            child: SizedBox.fromSize(
              size: pinSize,
              child: Align(
                alignment: const Alignment(0, -0.42),
                child: Icon(icon, color: Colors.white, size: 18),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinPainter extends CustomPainter {
  _PinPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final r = s.width / 2 - 2;
    final c = Offset(s.width / 2, r + 2);
    final path = Path()
      ..addOval(Rect.fromCircle(center: c, radius: r))
      ..moveTo(c.dx - r * 0.55, c.dy + r * 0.8)
      ..lineTo(c.dx, s.height - 1)
      ..lineTo(c.dx + r * 0.55, c.dy + r * 0.8)
      ..close();
    canvas
      ..drawShadow(path, Colors.black, 3, false)
      ..drawPath(path, Paint()..color = Colors.white);
    final inner = Path()
      ..addOval(Rect.fromCircle(center: c, radius: r - 3))
      ..moveTo(c.dx - r * 0.45, c.dy + r * 0.75)
      ..lineTo(c.dx, s.height - 5)
      ..lineTo(c.dx + r * 0.45, c.dy + r * 0.75)
      ..close();
    canvas.drawPath(inner, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PinPainter old) => old.color != color;
}

/// Ghim đỏ cho điểm vừa chọn (nhấn giữ / tìm kiếm) chưa lưu.
class DroppedPin extends StatelessWidget {
  const DroppedPin({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _PinPainter(const Color(0xFFEA4335)),
    child: SizedBox.fromSize(
      size: pinSize,
      child: const Align(
        alignment: Alignment(0, -0.42),
        child: Icon(Icons.circle, color: Colors.white, size: 10),
      ),
    ),
  );
}

/// Địa điểm đã lưu: tròn màu theo biểu tượng người dùng chọn.
class SavedPlacePin extends StatelessWidget {
  const SavedPlacePin({
    required this.icon,
    required this.color,
    this.selected = false,
    super.key,
  });
  final IconData icon;
  final Color color;
  final bool selected;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: selected ? 1.25 : 1,
    duration: const Duration(milliseconds: 200),
    child: Container(
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 4)],
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: Colors.white, size: 17),
    ),
  );
}

class DepotPin extends StatelessWidget {
  const DepotPin({super.key});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: AppColors.ink,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.white, width: 2.5),
      boxShadow: AppShadows.soft,
    ),
    child: const Icon(Icons.warehouse_rounded, color: Colors.white, size: 16),
  );
}

/// Chấm xanh "vị trí của tôi" — có quầng mờ, và nón chỉ hướng khi đang di chuyển.
class MyLocationDot extends StatelessWidget {
  const MyLocationDot({this.heading, this.mapRotation = 0, super.key});

  /// Hướng đi (độ). Null = đứng yên, không vẽ nón.
  final double? heading;
  final double mapRotation;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      if (heading != null)
        Transform.rotate(
          angle: (heading! + mapRotation) * math.pi / 180,
          child: CustomPaint(size: const Size(64, 64), painter: _ConePainter()),
        ),
      Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          color: const Color(0xFF1A73E8),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 6)],
        ),
      ),
    ],
  );
}

class _ConePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final c = s.center(Offset.zero);
    final rect = Rect.fromCircle(center: c, radius: s.width / 2);
    canvas.drawArc(
      rect,
      -math.pi / 2 - 0.5,
      1.0,
      true,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF1A73E8).withValues(alpha: 0.45),
            const Color(0xFF1A73E8).withValues(alpha: 0),
          ],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Mũi tên dẫn đường (lúc đang chỉ đường) — luôn chỉ lên trên vì bản đồ xoay theo xe.
class NavArrow extends StatelessWidget {
  const NavArrow({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 46,
    height: 46,
    decoration: const BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: Color(0x40000000), blurRadius: 10)],
    ),
    child: const Icon(
      Icons.navigation_rounded,
      color: Color(0xFF1A73E8),
      size: 30,
    ),
  );
}
