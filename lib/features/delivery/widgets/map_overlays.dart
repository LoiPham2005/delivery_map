import 'dart:math' as math;
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/connectivity.dart';
import '../../../core/traffic.dart';
import '../../../core/format.dart';
import '../../../core/geo.dart';
import '../../../core/location.dart';
import '../../../core/map_style.dart';
import '../../../design/app_theme.dart';
import '../../../shared/top_toast.dart';
import '../models/order.dart';
import '../models/place.dart';
import '../providers/saved_places_notifier.dart';
import '../providers/delivery_notifier.dart';
import '../providers/navigation_notifier.dart';

/// Thanh tìm kiếm kiểu Google Maps ở trên cùng.
class TopSearchBar extends ConsumerWidget {
  const TopSearchBar({
    required this.onSearch,
    required this.onReport,
    super.key,
  });
  final VoidCallback onSearch;
  final VoidCallback onReport;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(deliveryProvider);
    final done = d.orders.length - d.pendingCount;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(28),
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onSearch,
        child: Container(
          height: 56,
          padding: const EdgeInsets.only(left: 8, right: 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset('assets/brand/icon.png', width: 38),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Tìm đơn hoặc địa điểm…',
                  style: TextStyle(color: AppColors.muted, fontSize: 15.5),
                ),
              ),
              // Vòng tiến độ — chạm để xem báo cáo.
              GestureDetector(
                onTap: onReport,
                child: SizedBox(
                  width: 44,
                  height: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: d.orders.isEmpty ? 0 : done / d.orders.length,
                        strokeWidth: 3.5,
                        backgroundColor: AppColors.line,
                        valueColor: const AlwaysStoppedAnimation(
                          AppColors.success,
                        ),
                      ),
                      Text(
                        '$done/${d.orders.length}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Băng chỉ dẫn rẽ ở trên cùng khi đang dẫn đường.
class NavBanner extends ConsumerWidget {
  const NavBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (stepIndex, toStepM, route) = ref.watch(
      navigationProvider.select(
        (n) => (n.stepIndex, (n.toStepM / 10).round() * 10.0, n.route),
      ),
    );
    final steps = route?.steps;
    if (steps == null || steps.isEmpty) return const SizedBox.shrink();
    final step = steps[stepIndex.clamp(0, steps.length - 1)];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 18, 14),
          decoration: BoxDecoration(
            color: const Color(0xFF0B6E4F),
            borderRadius: BorderRadius.circular(20),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            children: [
              Icon(step.icon, color: Colors.white, size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatKm(toStepM),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      step.instruction,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    ).animate().fadeIn(duration: 200.ms).slideY(begin: -0.2);
  }
}

/// Cặp nút phóng to / thu nhỏ (một khối trắng bo tròn, như Google Maps).
class ZoomButtons extends StatelessWidget {
  const ZoomButtons({required this.onZoom, super.key});

  /// +1 = phóng to, −1 = thu nhỏ.
  final void Function(double delta) onZoom;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    elevation: 3,
    shadowColor: Colors.black38,
    borderRadius: BorderRadius.circular(24),
    clipBehavior: Clip.antiAlias,
    child: SizedBox(
      width: 48,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => onZoom(1),
            child: const SizedBox(
              height: 48,
              child: Center(
                child: Icon(Icons.add_rounded, color: AppColors.body),
              ),
            ),
          ),
          Container(height: 1, width: 28, color: AppColors.line),
          InkWell(
            onTap: () => onZoom(-1),
            child: const SizedBox(
              height: 48,
              child: Center(
                child: Icon(Icons.remove_rounded, color: AppColors.body),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Nút tròn trắng bên phải bản đồ (lớp bản đồ, vị trí của tôi…).
class MapRoundButton extends StatelessWidget {
  const MapRoundButton({
    required this.icon,
    required this.onTap,
    this.active = false,
    this.tooltip,
    super.key,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool active;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip ?? '',
    child: Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 3,
      shadowColor: Colors.black38,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            icon,
            color: active ? const Color(0xFF1A73E8) : AppColors.body,
          ),
        ),
      ),
    ),
  );
}

/// La bàn: chỉ hiện khi bản đồ đang xoay; kim đỏ luôn chỉ hướng Bắc.
/// Chạm: đang xoay → Bắc lên trên; Bắc đang ở trên → xoay theo hướng xe.
class CompassButton extends StatefulWidget {
  const CompassButton({
    required this.map,
    required this.onTap,
    this.alwaysVisible = false,
    super.key,
  });
  final MapController map;
  final VoidCallback onTap;

  /// Hiện cả khi Bắc đang ở trên (để chạm chuyển sang xoay theo hướng xe).
  final bool alwaysVisible;

  @override
  State<CompassButton> createState() => _CompassButtonState();
}

class _CompassButtonState extends State<CompassButton> {
  StreamSubscription<MapEvent>? _sub;
  double _rotation = 0;

  @override
  void initState() {
    super.initState();
    _sub = widget.map.mapEventStream.listen((e) {
      final r = e.camera.rotation;
      if ((r - _rotation).abs() > 0.5) setState(() => _rotation = r);
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final off = (_rotation % 360).abs();
    final visible = widget.alwaysVisible || (off > 1 && off < 359);
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: Material(
          color: Colors.white,
          shape: const CircleBorder(),
          elevation: 3,
          shadowColor: Colors.black38,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: widget.onTap,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Transform.rotate(
                angle: _rotation * math.pi / 180,
                child: const CustomPaint(painter: _NeedlePainter()),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NeedlePainter extends CustomPainter {
  const _NeedlePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const w = 6.0, h = 15.0;
    final north = Path()
      ..moveTo(c.dx, c.dy - h)
      ..lineTo(c.dx + w, c.dy)
      ..lineTo(c.dx - w, c.dy)
      ..close();
    final south = Path()
      ..moveTo(c.dx, c.dy + h)
      ..lineTo(c.dx + w, c.dy)
      ..lineTo(c.dx - w, c.dy)
      ..close();
    canvas
      ..drawPath(north, Paint()..color = const Color(0xFFE53935))
      ..drawPath(south, Paint()..color = const Color(0xFFB0B7C3));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Bảng chọn kiểu bản đồ (giống "Lớp bản đồ" của Google Maps).
Future<void> showMapStyleSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final current = ref.watch(mapStyleProvider);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Loại bản đồ',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final s in MapStyle.values)
                        GestureDetector(
                          onTap: () {
                            ref.read(mapStyleProvider.notifier).set(s);
                            Navigator.of(context).pop();
                          },
                          child: Column(
                            children: [
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: 72,
                                height: 72,
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: s == current
                                        ? const Color(0xFF1A73E8)
                                        : Colors.transparent,
                                    width: 2.5,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: _StyleThumb(s),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                s.label,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: s == current
                                      ? const Color(0xFF1A73E8)
                                      : AppColors.body,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Divider(),
                  const _TrafficToggle(),
                ],
              ),
            ),
          );
        },
      ),
    );

/// Bật / tắt lớp giao thông thời gian thực + chú thích màu.
class _TrafficToggle extends ConsumerWidget {
  const _TrafficToggle();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final on = ref.watch(trafficProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: on,
          onChanged: hasTrafficKey
              ? (v) => ref.read(trafficProvider.notifier).set(v)
              : null,
          secondary: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFFFEBEE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.traffic_rounded, color: Color(0xFFE53935)),
          ),
          title: const Text(
            'Giao thông',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            hasTrafficKey
                ? 'Mật độ xe thực tế, cập nhật vài phút một lần'
                : 'Chưa cấu hình TomTom API key',
          ),
        ),
        if (on)
          const Padding(
            padding: EdgeInsets.only(left: 56, top: 2),
            child: Row(
              children: [
                _Legend(Color(0xFF2E7D32), 'Thông'),
                SizedBox(width: 14),
                _Legend(Color(0xFFF9A825), 'Chậm'),
                SizedBox(width: 14),
                _Legend(Color(0xFFD32F2F), 'Kẹt'),
              ],
            ),
          ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 18,
        height: 5,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 5),
      Text(label, style: const TextStyle(fontSize: 12.5)),
    ],
  );
}

/// Ảnh thu nhỏ: 1 tile Hà Nội (z13) của từng kiểu.
class _StyleThumb extends StatelessWidget {
  const _StyleThumb(this.style);
  final MapStyle style;

  @override
  Widget build(BuildContext context) {
    final url = style.url
        .replaceAll('{z}', '14')
        .replaceAll('{x}', '13025')
        .replaceAll('{y}', '7206');
    final img = Image.network(
      url,
      fit: BoxFit.cover,
      headers: const {'User-Agent': 'com.goroute.delivery'},
      errorBuilder: (_, _, _) => Container(color: AppColors.bg),
    );
    final filter = style.filter;
    return filter == null
        ? img
        : ColorFiltered(colorFilter: filter, child: img);
  }
}

/// Nhắc bật định vị (khi chưa có quyền / GPS đang tắt).
/// Thanh đỏ báo máy mất mạng — bản đồ, chỉ đường, tối ưu tuyến đều cần mạng.
/// Có mạng lại thì tự ẩn và báo "Đã có mạng trở lại".
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(onlineProvider, (prev, next) {
      if (prev?.value == false && next.value == true) {
        showTopToast(context, 'Đã có mạng trở lại', icon: Icons.wifi_rounded);
      }
    });
    // Chưa biết (đang kiểm tra) thì coi như có mạng, khỏi nháy thanh đỏ lúc mở app.
    final online = ref.watch(onlineProvider).value ?? true;
    if (online) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: AppColors.danger,
          borderRadius: BorderRadius.circular(16),
          boxShadow: AppShadows.card,
        ),
        child: const Row(
          children: [
            Icon(Icons.wifi_off_rounded, color: Colors.white, size: 22),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Không có kết nối mạng',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Bật Wi-Fi hoặc dữ liệu di động để tải bản đồ và chỉ đường',
                    style: TextStyle(color: Colors.white, fontSize: 12.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ).animate().fadeIn().slideY(begin: -0.3),
    );
  }
}

class LocationPrompt extends ConsumerWidget {
  const LocationPrompt({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(myLocationProvider);
    final notifier = ref.read(myLocationProvider.notifier);
    final (title, action, onTap) = switch (loc.status) {
      LocationStatus.serviceOff => ('Định vị đang tắt', 'Bật', notifier.fix),
      LocationStatus.denied => (
        'Cho phép truy cập vị trí để chỉ đường',
        'Cho phép',
        notifier.fix,
      ),
      LocationStatus.deniedForever => (
        'Quyền vị trí đang bị chặn',
        'Mở cài đặt',
        notifier.fix,
      ),
      _ => (null, null, null),
    };
    if (title == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        children: [
          const Icon(Icons.location_off_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(color: Colors.white, fontSize: 13.5),
            ),
          ),
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF8AB4F8),
            ),
            child: Text(action!),
          ),
        ],
      ),
    ).animate().fadeIn().slideY(begin: -0.3);
  }
}

/// Danh sách mọi điểm giao theo thứ tự ghé.
Future<void> showStopList(
  BuildContext context, {
  required void Function(Order order) onPick,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  builder: (context) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: 0.7,
    maxChildSize: 0.92,
    builder: (context, scroll) => Consumer(
      builder: (context, ref, _) {
        final d = ref.watch(deliveryProvider);
        final me = ref.watch(myLocationProvider).position;
        final stops = d.stops;
        final etas = d.etas;
        final next = d.nextStop;
        return ListView.builder(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          itemCount: stops.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
                child: Text(
                  'Lộ trình hôm nay · ${stops.length} điểm',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              );
            }
            final o = stops[i - 1];
            return _StopRow(
              index: i,
              order: o,
              isNext: o.id == next?.id,
              isLast: i == stops.length,
              eta: i - 1 < etas.length ? etas[i - 1] : null,
              distance: me == null
                  ? null
                  : formatKm(metersBetween(me, o.location)),
              onTap: () {
                Navigator.of(context).pop();
                onPick(o);
              },
            );
          },
        );
      },
    ),
  ),
);

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.index,
    required this.order,
    required this.isNext,
    required this.isLast,
    required this.eta,
    required this.distance,
    required this.onTap,
  });

  final int index;
  final Order order;
  final bool isNext;
  final bool isLast;
  final DateTime? eta;
  final String? distance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = switch (order.status) {
      OrderStatus.delivered => AppColors.success,
      OrderStatus.failed => AppColors.danger,
      OrderStatus.pending => isNext ? AppColors.accent : AppColors.brand,
    };
    final sub = switch (order.status) {
      OrderStatus.delivered => 'Đã giao ${formatTime(order.proof!.at)}',
      OrderStatus.failed => order.proof!.failReason!.label,
      OrderStatus.pending => [
        if (eta != null) 'Dự kiến ${formatTime(eta!)}',
        ?distance,
      ].join(' · '),
    };
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Cột mốc + đường nối kiểu timeline.
          SizedBox(
            width: 36,
            child: Column(
              children: [
                const SizedBox(height: 14),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: order.isPending
                      ? Text(
                          '$index',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        )
                      : Icon(
                          order.status == OrderStatus.delivered
                              ? Icons.check_rounded
                              : Icons.close_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                ),
                if (!isLast)
                  Expanded(child: Container(width: 2, color: AppColors.line)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 4),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isNext ? AppColors.accentSoft : null,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order.customerName,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 15,
                              color: order.isPending
                                  ? AppColors.ink
                                  : AppColors.muted,
                            ),
                          ),
                          Text(
                            order.address,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (sub.isNotEmpty)
                            Text(
                              sub,
                              style: TextStyle(
                                color: order.isPending ? AppColors.body : color,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (order.codAmount > 0 && order.isPending)
                      Text(
                        formatMoney(order.codAmount),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.accent,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lưu / sửa địa điểm: đặt tên + chọn biểu tượng hiện trên bản đồ.
Future<void> showSavePlaceSheet(BuildContext context, Place place) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _SavePlaceSheet(place),
    );

class _SavePlaceSheet extends ConsumerStatefulWidget {
  const _SavePlaceSheet(this.place);
  final Place place;

  @override
  ConsumerState<_SavePlaceSheet> createState() => _SavePlaceSheetState();
}

class _SavePlaceSheetState extends ConsumerState<_SavePlaceSheet> {
  late final _name = TextEditingController(text: widget.place.name);
  late PlaceIcon _icon = widget.place.icon ?? PlaceIcon.star;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim().isEmpty
        ? widget.place.name
        : _name.text.trim();
    final saved = await ref
        .read(savedPlacesProvider.notifier)
        .save(widget.place, name: name, icon: _icon);
    ref.read(navigationProvider.notifier).updatePlace(saved);
    if (!mounted) return;
    Navigator.pop(context);
    showTopToast(
      context,
      'Đã lưu "$name"',
      icon: _icon.icon,
      color: _icon.color,
    );
  }

  Future<void> _remove() async {
    await ref.read(savedPlacesProvider.notifier).remove(widget.place.savedId!);
    ref.read(navigationProvider.notifier).updatePlace(widget.place.unsaved());
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.place.isSaved ? 'Sửa địa điểm' : 'Lưu địa điểm',
              style: text.titleMedium,
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _name,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'Tên gợi nhớ',
                filled: true,
                fillColor: AppColors.bg,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Biểu tượng trên bản đồ', style: text.labelLarge),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.95,
              children: [
                for (final i in PlaceIcon.values)
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setState(() => _icon = i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      decoration: BoxDecoration(
                        color: i == _icon
                            ? i.color.withValues(alpha: 0.12)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: i == _icon ? i.color : AppColors.line,
                          width: i == _icon ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: i.color,
                            child: Icon(i.icon, color: Colors.white, size: 20),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            i.label,
                            style: const TextStyle(fontSize: 12),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.bookmark_rounded),
              label: const Text('Lưu'),
            ),
            if (widget.place.isSaved)
              TextButton.icon(
                onPressed: _remove,
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Xoá khỏi đã lưu'),
              ),
          ],
        ),
      ),
    );
  }
}
