import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/geo.dart';
import '../models/nav_route.dart';
import '../models/route_plan.dart';

part 'routing_service.g.dart';

@Riverpod(keepAlive: true)
RoutingService routingService(Ref ref) => RoutingService(
  Dio(
    BaseOptions(
      baseUrl: 'https://router.project-osrm.org',
      connectTimeout: const Duration(seconds: 8),
      receiveTimeout: const Duration(seconds: 12),
    ),
  ),
);

/// Điểm cần ghé: mã đơn + toạ độ.
typedef Stop = ({String id, LatLng location});

/// Sắp tuyến giao hàng (bài toán người bán hàng — TSP).
///
/// Ưu tiên OSRM `/trip` (tối ưu trên mạng đường thật). Lỗi mạng → tự tính offline:
/// láng giềng gần nhất + 2-opt trên khoảng cách chim bay, để app vẫn dùng được.
class RoutingService {
  RoutingService(this._dio);
  final Dio _dio;

  /// Tốc độ giả định khi tính offline (xe máy nội thành).
  static const _offlineSpeedMps = 22 / 3.6;

  /// Chỉ đường từ [from] tới [to], có từng bước rẽ. Lỗi mạng → đường thẳng.
  Future<NavRoute> directions(LatLng from, LatLng to) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/route/v1/driving/${_coords([from, to])}',
        queryParameters: {
          'steps': 'true',
          'overview': 'full',
          'geometries': 'geojson',
        },
      );
      final route = (res.data!['routes'] as List).first as Map<String, dynamic>;
      final geometry = ((route['geometry'] as Map)['coordinates'] as List)
          .map(
            (c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
          )
          .toList();
      final steps = <NavStep>[];
      for (final leg in route['legs'] as List) {
        for (final st in (leg as Map)['steps'] as List) {
          final m = (st as Map)['maneuver'] as Map;
          final loc = m['location'] as List;
          steps.add(
            NavStep(
              type: m['type'] as String,
              modifier: m['modifier'] as String?,
              road: (st['name'] as String?) ?? '',
              location: LatLng(
                (loc[1] as num).toDouble(),
                (loc[0] as num).toDouble(),
              ),
              distanceM: (st['distance'] as num).toDouble(),
              exit: m['exit'] as int?,
            ),
          );
        }
      }
      return NavRoute(
        geometry: geometry,
        steps: steps,
        distanceM: (route['distance'] as num).toDouble(),
        durationS: (route['duration'] as num).toDouble(),
      );
    } on DioException {
      final d = metersBetween(from, to);
      return NavRoute(
        geometry: [from, to],
        steps: [
          NavStep(
            type: 'depart',
            modifier: null,
            road: '',
            location: from,
            distanceM: d,
          ),
          NavStep(
            type: 'arrive',
            modifier: null,
            road: '',
            location: to,
            distanceM: 0,
          ),
        ],
        distanceM: d,
        durationS: d / _offlineSpeedMps,
      );
    }
  }

  /// Sắp thứ tự ghé [stops] cho tổng quãng đường ngắn nhất, xuất phát từ [depot].
  ///
  /// Không có [endAt]: tuyến khép vòng về [depot]. Có [endAt]: kết thúc ở đó (vd đang
  /// ở giữa chuyến → đi nốt các đơn còn lại rồi về kho). [compare] = tính thêm quãng
  /// đường nếu đi theo thứ tự gốc (để khoe % tiết kiệm).
  Future<RoutePlan> optimize(
    LatLng depot,
    List<Stop> stops, {
    LatLng? endAt,
    bool compare = true,
  }) async {
    if (stops.isEmpty) {
      return const RoutePlan(
        orderIds: [],
        geometry: [],
        legs: [],
        stopGeometryIndex: [],
        fromRoadNetwork: false,
      );
    }
    try {
      if (!compare) return await _osrmTrip(depot, stops, endAt: endAt);
      final results = await Future.wait([
        _osrmTrip(depot, stops, endAt: endAt),
        _osrmRouteDistance([
          depot,
          ...stops.map((s) => s.location),
          endAt ?? depot,
        ]),
      ]);
      final plan = results[0] as RoutePlan;
      return plan.withUnoptimized(results[1] as double);
    } on DioException {
      return _offline(depot, stops, endAt: endAt);
    }
  }

  /// OSRM trip: điểm đầu cố định; khép vòng về đó, hoặc kết thúc cố định ở [endAt].
  Future<RoutePlan> _osrmTrip(
    LatLng depot,
    List<Stop> stops, {
    LatLng? endAt,
  }) async {
    final points = [depot, ...stops.map((s) => s.location), ?endAt];
    final res = await _dio.get<Map<String, dynamic>>(
      '/trip/v1/driving/${_coords(points)}',
      queryParameters: {
        'source': 'first',
        if (endAt == null) 'roundtrip': 'true',
        if (endAt != null) ...{'roundtrip': 'false', 'destination': 'last'},
        'geometries': 'geojson',
        'overview': 'full',
      },
    );
    final data = res.data!;
    if (data['code'] != 'Ok') {
      throw DioException(
        requestOptions: res.requestOptions,
        message: 'OSRM: ${data['code']}',
      );
    }
    final waypoints = (data['waypoints'] as List).cast<Map<String, dynamic>>();
    final trip = (data['trips'] as List).first as Map<String, dynamic>;

    // waypoints[i].waypoint_index = vị trí của điểm đầu vào i trong tuyến.
    final visit = List<int>.filled(points.length, 0);
    for (var i = 0; i < waypoints.length; i++) {
      visit[waypoints[i]['waypoint_index'] as int] = i;
    }
    // Bỏ điểm đầu, và điểm cuối nếu có [endAt] (không phải đơn).
    final orderedStopInputs = visit
        .skip(1)
        .take(stops.length)
        .map((i) => i - 1)
        .toList();

    final geometry = ((trip['geometry'] as Map)['coordinates'] as List)
        .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
        .toList();
    final legs = (trip['legs'] as List)
        .map(
          (l) => RouteLeg(
            distanceM: (l['distance'] as num).toDouble(),
            durationS: (l['duration'] as num).toDouble(),
          ),
        )
        .toList();

    // Điểm đã "bắt" vào đường (snapped) của từng điểm dừng, theo thứ tự ghé.
    final snapped = orderedStopInputs.map((i) {
      final loc = waypoints[i + 1]['location'] as List;
      return LatLng((loc[1] as num).toDouble(), (loc[0] as num).toDouble());
    }).toList();

    return RoutePlan(
      orderIds: orderedStopInputs.map((i) => stops[i].id).toList(),
      geometry: geometry,
      legs: legs,
      stopGeometryIndex: _indexStops(geometry, snapped, legs),
      fromRoadNetwork: true,
    );
  }

  /// Quãng đường thật nếu đi đúng thứ tự [points] (không tối ưu).
  Future<double> _osrmRouteDistance(List<LatLng> points) async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/route/v1/driving/${_coords(points)}',
      queryParameters: {'overview': 'false'},
    );
    final route = (res.data!['routes'] as List).first as Map;
    return (route['distance'] as num).toDouble();
  }

  // ---------------- Offline ----------------

  RoutePlan _offline(LatLng depot, List<Stop> stops, {LatLng? endAt}) {
    final pts = [depot, ...stops.map((s) => s.location), ?endAt];
    final end = endAt == null ? 0 : pts.length - 1;
    double d(int a, int b) => metersBetween(pts[a], pts[b]);
    double tourLen(List<int> t) {
      var s = 0.0;
      for (var i = 1; i < t.length; i++) {
        s += d(t[i - 1], t[i]);
      }
      return s;
    }

    // 1. Láng giềng gần nhất.
    final left = {for (var i = 1; i <= stops.length; i++) i};
    final tour = [0];
    while (left.isNotEmpty) {
      final last = tour.last;
      final next = left.reduce((a, b) => d(last, a) <= d(last, b) ? a : b);
      tour.add(next);
      left.remove(next);
    }
    tour.add(end);

    // 2. 2-opt: đảo đoạn nếu làm tuyến ngắn lại, lặp tới khi hết cải thiện.
    var improved = true;
    while (improved) {
      improved = false;
      for (var i = 1; i < tour.length - 2; i++) {
        for (var k = i + 1; k < tour.length - 1; k++) {
          final delta =
              d(tour[i - 1], tour[k]) +
              d(tour[i], tour[k + 1]) -
              d(tour[i - 1], tour[i]) -
              d(tour[k], tour[k + 1]);
          if (delta < -0.01) {
            final rev = tour.sublist(i, k + 1).reversed.toList();
            tour.replaceRange(i, k + 1, rev);
            improved = true;
          }
        }
      }
    }

    final geometry = tour.map((i) => pts[i]).toList();
    final legs = [
      for (var i = 1; i < tour.length; i++)
        RouteLeg(
          distanceM: d(tour[i - 1], tour[i]),
          durationS: d(tour[i - 1], tour[i]) / _offlineSpeedMps,
        ),
    ];
    final original = [for (var i = 0; i <= stops.length; i++) i, end];
    return RoutePlan(
      orderIds: tour
          .sublist(1, tour.length - 1)
          .map((i) => stops[i - 1].id)
          .toList(),
      geometry: geometry,
      legs: legs,
      stopGeometryIndex: [for (var i = 1; i < tour.length - 1; i++) i],
      fromRoadNetwork: false,
      unoptimizedDistanceM: tourLen(original),
    );
  }

  static String _coords(List<LatLng> pts) =>
      pts.map((p) => '${p.longitude},${p.latitude}').join(';');

  /// Tìm vị trí từng điểm dừng trên đường đi.
  ///
  /// Đường có thể đi ngang 1 điểm 2 lần (đi và về), nên chỉ tìm quanh mốc quãng đường
  /// dự kiến (cộng dồn các chặng) và không bao giờ lùi lại trước điểm dừng trước.
  static List<int> _indexStops(
    List<LatLng> geometry,
    List<LatLng> stops,
    List<RouteLeg> legs,
  ) {
    final cum = <double>[0];
    for (var i = 1; i < geometry.length; i++) {
      cum.add(cum.last + metersBetween(geometry[i - 1], geometry[i]));
    }
    final result = <int>[];
    var from = 0;
    var expected = 0.0;
    for (var s = 0; s < stops.length; s++) {
      expected += legs[s].distanceM;
      var best = -1;
      var bestD = double.infinity;
      for (var j = from; j < geometry.length; j++) {
        if ((cum[j] - expected).abs() > 600) continue;
        final d = metersBetween(geometry[j], stops[s]);
        if (d < bestD) {
          bestD = d;
          best = j;
        }
      }
      if (best < 0) best = nearestIndex(geometry, stops[s], from: from);
      result.add(best);
      from = best;
    }
    return result;
  }
}

extension on RoutePlan {
  RoutePlan withUnoptimized(double meters) => RoutePlan(
    orderIds: orderIds,
    geometry: geometry,
    legs: legs,
    stopGeometryIndex: stopGeometryIndex,
    fromRoadNetwork: fromRoadNetwork,
    unoptimizedDistanceM: meters,
  );
}
