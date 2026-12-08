import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/geo.dart';
import 'map_markers.dart';

/// Vị trí + hướng xe đang hiển thị trên màn hình.
class Pose {
  const Pose(this.position, this.heading);
  final LatLng position;
  final double heading;
}

/// Làm mượt chuyển động của xe giữa các lần cập nhật vị trí.
///
/// GPS chỉ báo ~1 lần/giây, giả lập 10 lần/giây — vẽ thẳng sẽ thấy xe "nhảy cóc".
/// Ở đây mỗi khung hình (60 fps) nội suy xe trượt đều từ điểm cũ tới điểm mới trong đúng
/// khoảng thời gian giữa 2 lần cập nhật, còn hướng xe thì xoay dần (không bẻ gắt ở khúc cua).
class PoseInterpolator {
  final pose = ValueNotifier<Pose?>(null);

  LatLng? _from, _to;
  Duration _segStart = Duration.zero;
  Duration _segLength = const Duration(milliseconds: 1000);
  Duration _lastTarget = Duration.zero;
  Duration _now = Duration.zero;
  Duration _lastFrame = Duration.zero;
  double _heading = 0;
  double _targetHeading = 0;

  /// Nhận vị trí mới. [snap] = đặt luôn (lần đầu, hoặc nhảy xa bất thường).
  void setTarget(LatLng p, double heading, {bool snap = false}) {
    final current = pose.value?.position;
    _targetHeading = heading;
    if (snap || current == null || metersBetween(current, p) > 500) {
      _from = p;
      _to = p;
      _heading = heading;
      _lastTarget = _now;
      pose.value = Pose(p, heading);
      return;
    }
    // Thời gian trượt = khoảng cách thời gian giữa 2 lần cập nhật (giới hạn 50ms–1.5s).
    final gap = _now - _lastTarget;
    _segLength = Duration(milliseconds: gap.inMilliseconds.clamp(50, 1500));
    _lastTarget = _now;
    _from = current;
    _to = p;
    _segStart = _now;
  }

  /// Gọi mỗi khung hình (từ Ticker).
  void tick(Duration elapsed) {
    final dt = (elapsed - _lastFrame).inMicroseconds / 1e6;
    _lastFrame = elapsed;
    _now = elapsed;
    final from = _from, to = _to;
    if (from == null || to == null) return;

    final t = _segLength.inMicroseconds == 0
        ? 1.0
        : ((elapsed - _segStart).inMicroseconds / _segLength.inMicroseconds)
              .clamp(0.0, 1.0);
    final pos = lerp(from, to, t);

    // Xoay dần về hướng đích theo đường ngắn nhất (hằng số thời gian ~0.25s).
    var diff = (_targetHeading - _heading) % 360;
    if (diff > 180) diff -= 360;
    if (diff < -180) diff += 360;
    final k = 1 - math.exp(-dt.clamp(0, 0.1) / 0.25);
    _heading = (_heading + diff * k) % 360;

    final old = pose.value;
    if (old != null &&
        old.position == pos &&
        (old.heading - _heading).abs() < 0.01) {
      return; // đứng yên → khỏi vẽ lại
    }
    pose.value = Pose(pos, _heading);
  }
}

/// Lớp vẽ xe / chấm xanh — tự vẽ lại theo [pose], không kéo cả màn hình vẽ lại.
class DriverLayer extends StatelessWidget {
  const DriverLayer({
    required this.pose,
    required this.navigating,
    this.accuracyM = 0,
    super.key,
  });

  final ValueNotifier<Pose?> pose;
  final bool navigating;
  final double accuracyM;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Pose?>(
    valueListenable: pose,
    builder: (context, p, _) {
      if (p == null) return const SizedBox.shrink();
      final camera = MapCamera.of(context);
      return Stack(
        children: [
          if (!navigating && accuracyM > 15)
            CircleLayer(
              circles: [
                CircleMarker(
                  point: p.position,
                  radius: accuracyM,
                  useRadiusInMeter: true,
                  color: const Color(0x1F1A73E8),
                  borderColor: const Color(0x4D1A73E8),
                  borderStrokeWidth: 1,
                ),
              ],
            ),
          MarkerLayer(
            rotate: true,
            markers: [
              Marker(
                point: p.position,
                width: navigating ? 46 : 64,
                height: navigating ? 46 : 64,
                child: navigating
                    ? Transform.rotate(
                        // Bản đồ đã xoay theo xe → mũi tên lệch bao nhiêu thì xoay bấy nhiêu.
                        angle: (p.heading + camera.rotation) * math.pi / 180,
                        child: const NavArrow(),
                      )
                    : MyLocationDot(
                        heading: p.heading == 0 ? null : p.heading,
                        mapRotation: camera.rotation,
                      ),
              ),
            ],
          ),
        ],
      );
    },
  );
}

/// Đường đi màu xanh; khi đang dẫn đường thì cắt bỏ đoạn đã đi qua (theo xe từng khung).
class RouteLayer extends StatefulWidget {
  const RouteLayer({
    required this.geometry,
    required this.pose,
    required this.trim,
    this.jams = const [],
    super.key,
  });

  final List<LatLng> geometry;
  final ValueNotifier<Pose?> pose;
  final bool trim;

  /// Khúc kẹt xe: (điểm đầu, điểm cuối trong `geometry`, màu) — tô đè lên đường xanh.
  final List<({int start, int end, Color color})> jams;

  @override
  State<RouteLayer> createState() => _RouteLayerState();
}

class _RouteLayerState extends State<RouteLayer> {
  int _idx = 0;

  @override
  void didUpdateWidget(RouteLayer old) {
    super.didUpdateWidget(old);
    if (!identical(old.geometry, widget.geometry)) _idx = 0;
  }

  /// Xe đang ở đoạn nào — chỉ đi tới (không nhảy sang chiều về ở chỗ quay đầu).
  int _advance(LatLng p) {
    final g = widget.geometry;
    var r = advanceAlong(g, _idx, p);
    if (r.offM > 80) r = advanceAlong(g, nearestSegment(g, p), p);
    return _idx = r.segment;
  }

  Polyline _line(List<LatLng> pts) => Polyline(
    points: pts,
    strokeWidth: 9,
    color: const Color(0xFF1A73E8),
    borderStrokeWidth: 2.5,
    borderColor: const Color(0xFF0D47A1),
  );

  /// Các khúc kẹt còn ở phía trước xe (`from` = đoạn xe đang đi, -1 = chưa đi).
  List<Polyline> _jams(int from, LatLng? car) {
    final g = widget.geometry;
    return [
      for (final j in widget.jams)
        if (j.end > from)
          Polyline(
            points: [
              if (car != null && j.start <= from) car,
              ...g.sublist(j.start <= from ? from + 1 : j.start, j.end + 1),
            ],
            // Cùng độ dày + viền như đường xanh → nhìn như một khúc của tuyến
            // đổi màu (giống Google Maps), không phải vạch lạc đè lên.
            strokeWidth: 9,
            color: j.color,
            borderStrokeWidth: 2.5,
            borderColor: Color.lerp(j.color, Colors.black, 0.3)!,
          ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.trim) {
      return PolylineLayer(
        polylines: [_line(widget.geometry), ..._jams(-1, null)],
      );
    }
    return ValueListenableBuilder<Pose?>(
      valueListenable: widget.pose,
      builder: (context, p, _) {
        final g = widget.geometry;
        if (p == null) {
          return PolylineLayer(polylines: [_line(g), ..._jams(-1, null)]);
        }
        final i = _advance(p.position);
        return PolylineLayer(
          polylines: [
            _line([p.position, ...g.skip(i + 1)]),
            ..._jams(i, p.position),
          ],
        );
      },
    );
  }
}
