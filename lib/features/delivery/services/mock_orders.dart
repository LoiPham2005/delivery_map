import 'package:latlong2/latlong.dart';

import '../models/order.dart';

/// Dữ liệu giả: 1 kho + 12 đơn quanh Cầu Giấy – Ba Đình – Đống Đa (Hà Nội).
/// Thứ tự trong danh sách là thứ tự đơn được tạo (lộn xộn) — chưa tối ưu.
const mockDepot = Depot(
  name: 'Kho Cầu Giấy',
  location: LatLng(21.0333, 105.7940),
);

/// Hạn giao tính từ lúc mở app để demo lúc nào cũng có đơn gấp.
List<Order> mockOrders() {
  final now = DateTime.now();
  DateTime inMinutes(int m) => now.add(Duration(minutes: m));
  return [
    Order(
      id: '1',
      code: 'DH2401',
      customerName: 'Nguyễn Thu Hà',
      phone: '0912000101',
      address: '86 Láng Hạ, Đống Đa',
      location: LatLng(21.0145, 105.8135),
      codAmount: 450000,
      dueBy: inMinutes(60),
    ),
    const Order(
      id: '2',
      code: 'DH2402',
      customerName: 'Trần Minh Quân',
      phone: '0912000102',
      address: '12 Phạm Văn Đồng, Bắc Từ Liêm',
      location: LatLng(21.0520, 105.7810),
      codAmount: 0,
      note: 'Gọi trước 15 phút',
    ),
    const Order(
      id: '3',
      code: 'DH2403',
      customerName: 'Lê Hoàng Yến',
      phone: '0912000103',
      address: '210 Kim Mã, Ba Đình',
      location: LatLng(21.0318, 105.8215),
      codAmount: 1250000,
    ),
    const Order(
      id: '4',
      code: 'DH2404',
      customerName: 'Phạm Đức Anh',
      phone: '0912000104',
      address: '35 Trần Duy Hưng, Cầu Giấy',
      location: LatLng(21.0102, 105.8003),
      codAmount: 320000,
      note: 'Để ở quầy lễ tân',
    ),
    const Order(
      id: '5',
      code: 'DH2405',
      customerName: 'Vũ Thị Mai',
      phone: '0912000105',
      address: '118 Tây Sơn, Đống Đa',
      location: LatLng(21.0080, 105.8240),
      codAmount: 780000,
    ),
    const Order(
      id: '6',
      code: 'DH2406',
      customerName: 'Đỗ Quang Huy',
      phone: '0912000106',
      address: '18 Hoàng Quốc Việt, Cầu Giấy',
      location: LatLng(21.0465, 105.7975),
      codAmount: 0,
    ),
    Order(
      id: '7',
      code: 'DH2407',
      customerName: 'Bùi Lan Phương',
      phone: '0912000107',
      address: '52 Nguyễn Chí Thanh, Đống Đa',
      location: LatLng(21.0235, 105.8095),
      codAmount: 560000,
      dueBy: inMinutes(25),
    ),
    const Order(
      id: '8',
      code: 'DH2408',
      customerName: 'Hoàng Văn Nam',
      phone: '0912000108',
      address: '7 Lê Đức Thọ, Nam Từ Liêm',
      location: LatLng(21.0300, 105.7700),
      codAmount: 210000,
    ),
    const Order(
      id: '9',
      code: 'DH2409',
      customerName: 'Ngô Bảo Châu',
      phone: '0912000109',
      address: '41 Đội Cấn, Ba Đình',
      location: LatLng(21.0365, 105.8250),
      codAmount: 990000,
    ),
    const Order(
      id: '10',
      code: 'DH2410',
      customerName: 'Đinh Khánh Linh',
      phone: '0912000110',
      address: '9 Trung Kính, Cầu Giấy',
      location: LatLng(21.0180, 105.7920),
      codAmount: 150000,
    ),
    const Order(
      id: '11',
      code: 'DH2411',
      customerName: 'Tạ Thanh Tùng',
      phone: '0912000111',
      address: '27 Liễu Giai, Ba Đình',
      location: LatLng(21.0380, 105.8170),
      codAmount: 0,
      note: 'Hàng dễ vỡ',
    ),
    const Order(
      id: '12',
      code: 'DH2412',
      customerName: 'Mai Phương Thảo',
      phone: '0912000112',
      address: '64 Thái Hà, Đống Đa',
      location: LatLng(21.0125, 105.8210),
      codAmount: 640000,
    ),
  ];
}
