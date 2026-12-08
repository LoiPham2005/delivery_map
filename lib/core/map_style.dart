import 'package:flutter/material.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'map_style.g.dart';

/// Các kiểu bản đồ — đều là nguồn miễn phí, không cần API key.
enum MapStyle {
  standard(
    'Mặc định',
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    '© OpenStreetMap contributors',
  ),
  satellite(
    'Vệ tinh',
    'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
    '© Esri, Maxar, Earthstar Geographics',
  ),
  terrain(
    'Địa hình',
    'https://tile.opentopomap.org/{z}/{x}/{y}.png',
    '© OpenStreetMap contributors, © OpenTopoMap (CC-BY-SA)',
  ),
  night(
    'Ban đêm',
    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    '© OpenStreetMap contributors',
  );

  const MapStyle(this.label, this.url, this.attribution);
  final String label;
  final String url;
  final String attribution;

  /// Lớp phủ tên đường cho ảnh vệ tinh.
  String? get labelsUrl => this == satellite
      ? 'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}'
      : null;

  /// Bộ lọc màu đè lên tile — chỉ dùng cho ban đêm (lọc toàn lớp tốn GPU).
  ColorFilter? get filter => switch (this) {
    night => const ColorFilter.matrix(_dark),
    _ => null,
  };

  /// Bật lớp giao thông: làm nhạt nền (bớt màu, sáng lên) như Google Maps để vạch
  /// xanh/vàng/đỏ nổi bật — nền OSM tô cam/vàng sẵn đường lớn, dễ nhầm là kẹt xe.
  /// Vệ tinh / ban đêm giữ nguyên.
  ColorFilter? get trafficFilter => switch (this) {
    standard || terrain => const ColorFilter.matrix(_muted),
    _ => filter,
  };

  bool get isDark => this == satellite || this == night;
}

// Giữ 20% màu gốc, rồi pha 15% trắng → nền xám nhạt, chữ vẫn đọc được.
const _muted = <double>[
  0.315, 0.486, 0.049, 0, 38, //
  0.145, 0.656, 0.049, 0, 38,
  0.145, 0.486, 0.219, 0, 38,
  0, 0, 0, 1, 0,
];

// Đảo màu + xoay sắc độ → nền xám than, đường sáng.
const _dark = <double>[
  -0.62, -0.30, -0.08, 0, 230, //
  -0.25, -0.66, -0.09, 0, 232,
  -0.25, -0.30, -0.45, 0, 240,
  0, 0, 0, 1, 0,
];

@Riverpod(keepAlive: true)
class MapStyleNotifier extends _$MapStyleNotifier {
  static const _key = 'map_style';

  @override
  MapStyle build() {
    SharedPreferences.getInstance().then((p) {
      final saved = p.getString(_key);
      final match = MapStyle.values.where((s) => s.name == saved);
      if (match.isNotEmpty) state = match.first;
    });
    return MapStyle.standard;
  }

  Future<void> set(MapStyle style) async {
    state = style;
    (await SharedPreferences.getInstance()).setString(_key, style.name);
  }
}
