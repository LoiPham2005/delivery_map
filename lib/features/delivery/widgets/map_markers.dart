import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/order.dart';

/// Ghim đơn: số thứ tự ghé + màu theo trạng thái. Điểm kế tiếp to hơn, viền cam.
class OrderPin extends StatelessWidget {
  const OrderPin({
    required this.order,
    required this.label,
    required this.isNext,
    super.key,
  });

  final Order order;
  final String label;
  final bool isNext;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (color, icon) = switch (order.status) {
      OrderStatus.delivered => (const Color(0xFF2E7D32), Icons.check),
      OrderStatus.failed => (scheme.error, Icons.close),
      OrderStatus.pending => (
        isNext ? const Color(0xFFF57C00) : scheme.primary,
        null,
      ),
    };
    final size = isNext ? 38.0 : 30.0;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2.5),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      alignment: Alignment.center,
      child: icon != null
          ? Icon(icon, size: 16, color: Colors.white)
          : Text(
              label,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: isNext ? 15 : 13,
              ),
            ),
    );
  }
}

class DepotPin extends StatelessWidget {
  const DepotPin({super.key});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: const Color(0xFF263238),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
    ),
    alignment: Alignment.center,
    child: const Icon(Icons.warehouse_rounded, color: Colors.white, size: 18),
  );
}

/// Xe của tài xế: mũi tên xoay theo hướng đi.
class DriverPin extends StatelessWidget {
  const DriverPin({required this.heading, super.key});
  final double heading;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.35),
          blurRadius: 12,
          spreadRadius: 4,
        ),
      ],
    ),
    alignment: Alignment.center,
    child: Transform.rotate(
      angle: heading * math.pi / 180,
      child: Icon(
        Icons.navigation_rounded,
        color: Theme.of(context).colorScheme.primary,
        size: 26,
      ),
    ),
  );
}
