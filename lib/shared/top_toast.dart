import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../design/app_theme.dart';

OverlayEntry? _current;
Timer? _timer;

/// Thông báo nhỏ ở góc trên bên trái — không che thẻ / nút ở đáy màn hình.
void showTopToast(
  BuildContext context,
  String message, {
  IconData icon = Icons.check_circle_rounded,
  Color color = AppColors.success,
  Duration duration = const Duration(milliseconds: 2500),
}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  _timer?.cancel();
  _current?.remove();

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => Positioned(
      top: MediaQuery.paddingOf(context).top + 8,
      left: 12,
      right: 72,
      child:
          Align(
                alignment: Alignment.topLeft,
                child: Material(
                  color: Colors.transparent,
                  child: GestureDetector(
                    onTap: () {
                      if (_current == entry) {
                        entry.remove();
                        _current = null;
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
                      decoration: BoxDecoration(
                        color: AppColors.ink,
                        borderRadius: BorderRadius.circular(14),
                        boxShadow: AppShadows.card,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, color: color, size: 18),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              message,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              )
              .animate()
              .fadeIn(duration: 180.ms)
              .slideY(
                begin: -0.6,
                duration: 260.ms,
                curve: Curves.easeOutCubic,
              ),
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
