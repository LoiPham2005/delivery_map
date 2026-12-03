import 'package:latlong2/latlong.dart';

/// Một chặng: từ điểm trước tới điểm dừng tiếp theo.
class RouteLeg {
  const RouteLeg({required this.distanceM, required this.durationS});
  final double distanceM;
  final double durationS;
}

/// Kết quả sắp tuyến: thứ tự ghé + đường đi bám theo đường thật.
///
/// Tuyến khép kín: kho → các điểm giao → về kho, nên `legs.length == orderIds.length + 1`.
class RoutePlan {
  const RoutePlan({
    required this.orderIds,
    required this.geometry,
    required this.legs,
    required this.stopGeometryIndex,
    required this.fromRoadNetwork,
    this.unoptimizedDistanceM,
  });

  /// Mã đơn theo thứ tự ghé.
  final List<String> orderIds;

  /// Toàn bộ đường đi (kho → ... → kho).
  final List<LatLng> geometry;
  final List<RouteLeg> legs;

  /// Vị trí của điểm dừng thứ i trên [geometry] — để biết xe đã qua điểm nào.
  final List<int> stopGeometryIndex;

  /// true = đường thật từ OSRM; false = tính tạm offline theo đường chim bay.
  final bool fromRoadNetwork;

  /// Quãng đường nếu đi theo thứ tự đơn gốc (chưa tối ưu) — để khoe tiết kiệm.
  final double? unoptimizedDistanceM;

  double get distanceM => legs.fold(0, (s, l) => s + l.distanceM);
  double get durationS => legs.fold(0, (s, l) => s + l.durationS);

  /// % quãng đường tiết kiệm so với thứ tự gốc.
  double? get savingPercent {
    final base = unoptimizedDistanceM;
    if (base == null || base <= 0) return null;
    return (base - distanceM) / base * 100;
  }
}
