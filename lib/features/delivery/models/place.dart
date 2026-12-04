import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Biểu tượng để đánh dấu địa điểm đã lưu trên bản đồ.
enum PlaceIcon {
  star('Yêu thích', Icons.star_rounded, Color(0xFFF4B400)),
  home('Nhà', Icons.home_rounded, Color(0xFF1A73E8)),
  warehouse('Kho', Icons.warehouse_rounded, Color(0xFF3949AB)),
  fuel('Đổ xăng', Icons.local_gas_station_rounded, Color(0xFFE53935)),
  // Không dùng cam: cam dành riêng cho ghim "đơn kế tiếp".
  food('Ăn uống', Icons.restaurant_rounded, Color(0xFFD81B60)),
  parking('Đỗ xe', Icons.local_parking_rounded, Color(0xFF546E7A)),
  post('Gửi hàng', Icons.local_post_office_rounded, Color(0xFF43A047)),
  flag('Khác', Icons.flag_rounded, Color(0xFF8E24AA));

  const PlaceIcon(this.label, this.icon, this.color);
  final String label;
  final IconData icon;
  final Color color;
}

/// Một điểm bất kỳ trên bản đồ (không phải đơn giao): chọn bằng nhấn giữ, tìm kiếm,
/// hoặc đã lưu kèm biểu tượng.
class Place {
  const Place({
    required this.name,
    required this.location,
    this.address,
    this.savedId,
    this.icon,
  });

  final String name;
  final String? address;
  final LatLng location;

  /// Khác null = đã lưu.
  final String? savedId;
  final PlaceIcon? icon;

  bool get isSaved => savedId != null;

  Place copyWith({
    String? name,
    String? address,
    String? savedId,
    PlaceIcon? icon,
  }) => Place(
    name: name ?? this.name,
    address: address ?? this.address,
    location: location,
    savedId: savedId ?? this.savedId,
    icon: icon ?? this.icon,
  );

  /// Bỏ trạng thái đã lưu (vừa xoá khỏi danh sách).
  Place unsaved() => Place(name: name, address: address, location: location);

  Map<String, Object?> toJson() => {
    'id': savedId,
    'name': name,
    'address': address,
    'lat': location.latitude,
    'lng': location.longitude,
    'icon': icon?.name,
  };

  factory Place.fromJson(Map<String, Object?> j) => Place(
    savedId: j['id'] as String?,
    name: j['name']! as String,
    address: j['address'] as String?,
    location: LatLng(
      (j['lat']! as num).toDouble(),
      (j['lng']! as num).toDouble(),
    ),
    icon: PlaceIcon.values.where((e) => e.name == j['icon']).firstOrNull,
  );
}
