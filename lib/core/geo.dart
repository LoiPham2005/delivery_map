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
