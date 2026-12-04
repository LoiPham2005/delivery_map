import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../design/app_theme.dart';

OverlayEntry? _current;
Timer? _timer;

/// Thông báo nổi ở đầu màn hình — không che thẻ / nút ở đáy màn hình.
void showTopToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_circle_rounded,
  Color color = AppColors.success,
  Duration duration = const Duration(milliseconds: 3000),
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  _timer?.cancel();
  _current?.remove();

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      left: 12,
      right: 12,
      child:
          Material(
                color: Colors.transparent,
                child: GestureDetector(
                  onTap: () {
                    if (_current == entry) {
                      entry.remove();
                      _current = null;
                    }
                  },
                  // Nền màu đậm theo loại thông báo (xanh = thành công, đỏ = lỗi), chữ to,
                  // biểu tượng trong vòng tròn — nổi hẳn trên bản đồ.
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.4),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(icon, color: color, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            message,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              )
              .animate()
              .fadeIn(duration: 180.ms)
              .slideY(begin: -0.6, duration: 320.ms, curve: Curves.easeOutBack),
    ),
  );

  _current = entry;
  overlay.insert(entry);
  _timer = Timer(duration, () {
    if (_current == entry) {
      entry.remove();
      _current = null;
    }
  });
}
