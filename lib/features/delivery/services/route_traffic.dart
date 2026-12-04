import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/geo.dart';
import '../../../core/traffic.dart';
import '../models/nav_route.dart';

part 'route_traffic.g.dart';

/// Một khúc đường đang chậm / kẹt trên tuyến: chỉ số điểm [start, end] trong
/// `route.geometry` + màu để tô đè lên đường xanh (giống Google Maps).
class TrafficSpan {
  const TrafficSpan(this.start, this.end, this.color);
  final int start;
  final int end;
  final Color color;
}

/// Kẹt xe dọc tuyến đang đi, lấy từ TomTom Routing (`sectionType=traffic`).
///
/// Gửi chính hình tuyến OSRM làm `supportingPoints` để TomTom dựng lại đúng con
/// đường đó, rồi đối chiếu từng khúc kẹt về chỉ số điểm trên tuyến của app.
/// Tự làm mới 2 phút/lần. Không có key / mất mạng → không tô gì.
@riverpod
Future<List<TrafficSpan>> routeTraffic(Ref ref, NavRoute route) async {
  if (!hasTrafficKey || route.geometry.length < 2) return const [];
  final timer = Timer(const Duration(minutes: 2), ref.invalidateSelf);
  ref.onDispose(timer.cancel);

  final g = route.geometry;
  String ll(LatLng p) => '${p.latitude},${p.longitude}';
  try {
    final res = await Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 8),
        receiveTimeout: const Duration(seconds: 12),
      ),
    ).post<Map<String, dynamic>>(
      'https://api.tomtom.com/routing/1/calculateRoute/'
      '${ll(g.first)}:${ll(g.last)}/json',
      queryParameters: {
        'key': tomtomKey,
        'traffic': true,
        'sectionType': 'traffic',
        'travelMode': 'car',
      },
      data: {
        'supportingPoints': [
          for (final p in g) {'latitude': p.latitude, 'longitude': p.longitude},
        ],
      },
    );
    final r = (res.data!['routes'] as List).first as Map<String, dynamic>;
    final pts = [
      for (final leg in r['legs'] as List)
        for (final p in (leg as Map)['points'] as List)
          LatLng(
            (p['latitude'] as num).toDouble(),
            (p['longitude'] as num).toDouble(),
          ),
    ];
    final spans = <TrafficSpan>[];
    for (final s in (r['sections'] as List? ?? const [])) {
      final m = s as Map<String, dynamic>;
      if (m['sectionType'] != 'TRAFFIC') continue;
      final color = _color(m);
      if (color == null) continue;
      final a = (m['startPointIndex'] as num).toInt();
      final b = (m['endPointIndex'] as num).toInt();
      if (a >= pts.length || b >= pts.length || a >= b) continue;
      final start = nearestSegment(g, pts[a]);
      final end = (nearestSegment(g, pts[b]) + 1).clamp(0, g.length - 1);
      if (end > start) spans.add(TrafficSpan(start, end, color));
    }
    return spans;
  } catch (_) {
    return const [];
  }
}

/// Màu theo mức trễ TomTom: 1 chậm → cam, 2 → cam đỏ, 3–4 / tắc đường → đỏ.
Color? _color(Map<String, dynamic> s) {
  if (s['simpleCategory'] == 'ROAD_CLOSURE') return const Color(0xFF8B0000);
  return switch ((s['magnitudeOfDelay'] as num?)?.toInt() ?? 0) {
    1 => const Color(0xFFF9A825),
    2 => const Color(0xFFEF6C00),
    3 || 4 => const Color(0xFFD93025),
    _ => s['simpleCategory'] == 'JAM' ? const Color(0xFFEF6C00) : null,
  };
}
