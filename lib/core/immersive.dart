import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Ẩn thanh điều hướng hệ thống (Android) sau 3 giây không đụng màn hình.
/// Vuốt từ mép dưới là hiện lại, chạm xong 3 giây lại tự ẩn. Thanh trạng thái vẫn giữ.
class AutoHideNavBar extends StatefulWidget {
  const AutoHideNavBar({required this.child, super.key});
  final Widget child;

  @override
  State<AutoHideNavBar> createState() => _AutoHideNavBarState();
}

class _AutoHideNavBarState extends State<AutoHideNavBar> {
  static const _delay = Duration(seconds: 3);
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
      ),
    );
    // Chỉ khi thanh HIỆN lại (vuốt mép) mới hẹn ẩn. Gọi cả lúc vừa ẩn xong thì
    // ẩn → báo đổi → hẹn ẩn → … lặp mãi, cửa sổ app đổi kích thước liên tục.
    SystemChrome.setSystemUIChangeCallback((visible) async {
      if (visible) _schedule();
    });
    _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(_delay, () {
      SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: [SystemUiOverlay.top],
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerUp: (_) => _schedule(),
    child: widget.child,
  );
}
