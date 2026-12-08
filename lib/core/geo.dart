import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

const _distance = Distance(roundResult: false);

/// Khoảng cách 2 điểm (mét), theo đường chim bay.
double metersBetween(LatLng a, LatLng b) =>
    _distance.as(LengthUnit.Meter, a, b);

/// Hướng đi từ [a] tới [b], độ (0 = Bắc, theo chiều kim đồng hồ).
double bearingBetween(LatLng a, LatLng b) {
  final b0 = _distance.bearing(a, b);
  return b0 < 0 ? b0 + 360 : b0;
}

/// Độ dài 1 polyline (mét).
double polylineLength(List<LatLng> points) {
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += metersBetween(points[i - 1], points[i]);
  }
  return total;
}

/// Chỉ số điểm trên [line] gần [p] nhất, chỉ xét từ [from] trở đi.
int nearestIndex(List<LatLng> line, LatLng p, {int from = 0}) {
  var best = from;
  var bestD = double.infinity;
  for (var i = from; i < line.length; i++) {
    final d = metersBetween(line[i], p);
    if (d < bestD) {
      bestD = d;
      best = i;
    }
  }
  return best;
}

/// Nội suy giữa 2 điểm, t ∈ [0,1].
LatLng lerp(LatLng a, LatLng b, double t) => LatLng(
  a.latitude + (b.latitude - a.latitude) * t,
  a.longitude + (b.longitude - a.longitude) * t,
);

String formatKm(double meters) => meters < 1000
    ? '${meters.round()} m'
    : '${(meters / 1000).toStringAsFixed(1)} km';

String formatDuration(double seconds) {
  final m = (seconds / 60).round();
  if (m < 60) return '$m phút';
  return '${m ~/ 60}h${(m % 60).toString().padLeft(2, '0')}';
}

double clamp01(double v) => math.max(0, math.min(1, v));

/// Kết quả dò vị trí trên tuyến: đang ở đoạn [segment] (g[segment] → g[segment+1]),
/// cách tuyến [offM] mét.
typedef RouteProgress = ({int segment, double offM});

/// Dò xe đang ở đoạn nào của tuyến, CHỈ ĐI TỚI từ đoạn [from].
///
/// Không tìm "điểm gần nhất" (kể cả trong cửa sổ): ở chỗ quay đầu, chiều về chạy sát
/// chiều đi (cách ~10 m) nên điểm gần nhất dễ rơi sang chiều về → tưởng đã quay đầu
/// xong, cắt mất cả đoạn phía trước. Ở đây chỉ bước sang đoạn kế khi xe đã đi QUA
/// cuối đoạn hiện tại (hình chiếu vượt điểm cuối), hoặc đoạn ngay phía trước (≤ 60 m)
/// sát xe hơn hẳn.
RouteProgress advanceAlong(List<LatLng> g, int from, LatLng p) {
  if (g.length < 2) return (segment: 0, offM: 0);
  var i = from.clamp(0, g.length - 2);
  while (true) {
    final (t, off) = _project(g[i], g[i + 1], p);
    if (t >= 1 && i < g.length - 2) {
      i++; // đã qua cuối đoạn → sang đoạn kế
      continue;
    }
    // GPS ~1 lần/giây có thể "nhảy" qua chỗ quay đầu mà không lần nào rơi đúng sau
    // điểm cuối đoạn → nhìn trước tối đa 60 m dọc tuyến: đoạn nào sát xe hơn hẳn thì
    // xe đã sang đó. Giới hạn 60 m giữ chiều về ở xa chưa bị bắt nhầm.
    var bestJ = i;
    var bestOff = off;
    // Tính từ chỗ xe (hình chiếu) chứ không từ đầu đoạn — đoạn dài 300 m thì đầu
    // đoạn đã ở rất xa sau lưng.
    var ahead = (1 - clamp01(t)) * metersBetween(g[i], g[i + 1]);
    for (var j = i + 1; j < g.length - 1 && ahead <= 60; j++) {
      final (_, d) = _project(g[j], g[j + 1], p);
      ahead += metersBetween(g[j], g[j + 1]);
      if (d + 3 < bestOff) {
        bestOff = d;
        bestJ = j;
      }
    }
    if (bestJ == i) return (segment: i, offM: off);
    i = bestJ;
  }
}

/// Chiếu [p] lên đoạn a→b (mét, xấp xỉ phẳng — đủ chính xác cho vài trăm mét).
/// Trả về (t, khoảng cách): t < 0 trước a, 0..1 trên đoạn, > 1 đã qua b.
(double, double) _project(LatLng a, LatLng b, LatLng p) {
  final k = math.cos(a.latitude * math.pi / 180) * 111320;
  const m = 110540.0;
  final bx = (b.longitude - a.longitude) * k,
      by = (b.latitude - a.latitude) * m;
  final px = (p.longitude - a.longitude) * k,
      py = (p.latitude - a.latitude) * m;
  final len2 = bx * bx + by * by;
  if (len2 == 0) return (1.0, math.sqrt(px * px + py * py));
  final t = (px * bx + py * by) / len2;
  final c = clamp01(t);
  final dx = px - bx * c, dy = py - by * c;
  return (t, math.sqrt(dx * dx + dy * dy));
}

/// Khoảng cách (m) từ [p] tới đoạn thẳng [a]–[b].
double distanceToSegment(LatLng a, LatLng b, LatLng p) => _project(a, b, p).$2;

/// Đoạn gần [p] nhất trên cả tuyến (dùng khi xe đã lệch hẳn khỏi đường).
int nearestSegment(List<LatLng> g, LatLng p) {
  var best = 0;
  var bestD = double.infinity;
  for (var i = 0; i < g.length - 1; i++) {
    final (_, d) = _project(g[i], g[i + 1], p);
    if (d < bestD) {
      bestD = d;
      best = i;
    }
  }
  return best;
}
