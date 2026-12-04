import 'package:latlong2/latlong.dart';

import '../models/order.dart';

/// Dữ liệu giả: 1 kho + 6 đơn, mỗi điểm nằm ngay trên một trục đường lớn quanh
/// Cầu Giấy – Ba Đình – Đống Đa (Kim Mã, Nguyễn Chí Thanh, Láng Hạ…) để đường chỉ
/// dẫn thẳng, ít rẽ vào ngõ. Toạ độ đã "bắt" vào đúng tim đường qua OSRM /nearest.
/// Thứ tự trong danh sách là thứ tự đơn được tạo (lộn xộn) — chưa tối ưu.
const mockDepot = Depot(
  name: 'Kho Cầu Giấy',
  location: LatLng(21.031142, 105.800159), // Đường Cầu Giấy
);

/// Hạn giao tính từ lúc mở app để demo lúc nào cũng có đơn gấp.
List<Order> mockOrders() {
  final now = DateTime.now();
  DateTime inMinutes(int m) => now.add(Duration(minutes: m));
  return [
    const Order(
      id: '1',
      code: 'DH2401',
      customerName: 'Lê Hoàng Yến',
      phone: '0912000101',
      address: '210 Kim Mã, Ba Đình',
      location: LatLng(21.031555, 105.822482),
      codAmount: 1250000,
    ),
    const Order(
      id: '2',
      code: 'DH2402',
      customerName: 'Phạm Đức Anh',
      phone: '0912000102',
      address: '35 Trần Duy Hưng, Cầu Giấy',
      location: LatLng(21.010213, 105.799289),
      codAmount: 320000,
      note: 'Để ở quầy lễ tân',
    ),
    const Order(
      id: '3',
      code: 'DH2403',
      customerName: 'Đỗ Quang Huy',
      phone: '0912000103',
      address: '18 Hoàng Quốc Việt, Cầu Giấy',
      location: LatLng(21.0463, 105.797507),
      codAmount: 0,
      note: 'Gọi trước 15 phút',
    ),
    Order(
      id: '4',
      code: 'DH2404',
      customerName: 'Nguyễn Thu Hà',
      phone: '0912000104',
      address: '86 Láng Hạ, Đống Đa',
      location: const LatLng(21.014511, 105.813481),
      codAmount: 450000,
      dueBy: inMinutes(60),
    ),
    const Order(
      id: '5',
      code: 'DH2405',
      customerName: 'Tạ Thanh Tùng',
      phone: '0912000105',
      address: '144 Xuân Thủy, Cầu Giấy',
      location: LatLng(21.036515, 105.786),
      codAmount: 0,
      note: 'Hàng dễ vỡ',
    ),
    Order(
      id: '6',
      code: 'DH2406',
      customerName: 'Bùi Lan Phương',
      phone: '0912000106',
      address: '52 Nguyễn Chí Thanh, Đống Đa',
      location: const LatLng(21.02353, 105.81044),
      codAmount: 560000,
      dueBy: inMinutes(25),
    ),
  ];
}
