import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../models/place.dart';

part 'place_service.g.dart';

@Riverpod(keepAlive: true)
PlaceService placeService(Ref ref) => PlaceService();

/// Tìm địa điểm + đổi toạ độ ra địa chỉ, dùng Nominatim (OpenStreetMap) miễn phí.
///
/// Giới hạn ~1 yêu cầu/giây và số nhà ở Việt Nam chưa đầy đủ — đủ cho demo. Làm thật
/// thì thay class này bằng Goong / Vietmap / Google Places, phần còn lại giữ nguyên.
class PlaceService {
  final _dio = Dio(
    BaseOptions(
      baseUrl: 'https://nominatim.openstreetmap.org',
      headers: {'User-Agent': 'GoRoute-demo/1.0'},
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 8),
    ),
  );

  /// Toạ độ → tên + địa chỉ ngắn. Lỗi mạng thì trả null.
  Future<Place?> reverse(LatLng p) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/reverse',
        queryParameters: {
          'lat': p.latitude,
          'lon': p.longitude,
          'format': 'jsonv2',
          'zoom': 18,
          'accept-language': 'vi',
        },
      );
      final j = res.data;
      if (j == null || j['display_name'] == null) return null;
      return _parse(j, location: p);
    } catch (_) {
      return null;
    }
  }

  /// Tìm theo tên đường, toà nhà, địa danh… ưu tiên quanh [near].
  Future<List<Place>> search(String query, {LatLng? near}) async {
    try {
      final res = await _dio.get<List<dynamic>>(
        '/search',
        queryParameters: {
          'q': query,
          'format': 'jsonv2',
          'limit': 8,
          'accept-language': 'vi',
          'countrycodes': 'vn',
          // Ô ưu tiên ~30 km quanh người dùng (không bắt buộc nằm trong).
          if (near != null)
            'viewbox':
                '${near.longitude - 0.3},${near.latitude + 0.3},'
                '${near.longitude + 0.3},${near.latitude - 0.3}',
        },
      );
      return [
        for (final j in res.data ?? const [])
          if (j is Map<String, dynamic>)
            _parse(
              j,
              location: LatLng(
                double.parse('${j['lat']}'),
                double.parse('${j['lon']}'),
              ),
            ),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// "86, Phố Láng Hạ, Phường Láng Hạ, Quận Đống Đa, Hà Nội, 11500, Việt Nam"
  /// → tên "86 Phố Láng Hạ", địa chỉ "Phường Láng Hạ, Quận Đống Đa, Hà Nội".
  static Place _parse(Map<String, dynamic> j, {required LatLng location}) {
    final parts = '${j['display_name']}'
        .split(', ')
        .where((s) => s != 'Việt Nam' && !RegExp(r'^\d{5,6}$').hasMatch(s))
        .toList();
    var name = '${j['name'] ?? ''}'.trim();
    var rest = parts;
    if (name.isEmpty && parts.isNotEmpty) {
      final numbered = parts.length > 1 && RegExp(r'^\d').hasMatch(parts[0]);
      name = numbered ? '${parts[0]} ${parts[1]}' : parts[0];
      rest = parts.skip(numbered ? 2 : 1).toList();
    } else if (parts.isNotEmpty && parts.first == name) {
      rest = parts.skip(1).toList();
    }
    return Place(
      name: name.isEmpty ? 'Điểm đã chọn' : name,
      address: rest.take(3).join(', '),
      location: location,
    );
  }
}
