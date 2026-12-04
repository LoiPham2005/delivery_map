import 'dart:typed_data';

import 'package:latlong2/latlong.dart';

enum OrderStatus { pending, delivered, failed }

/// Lý do giao không thành công — tài xế chọn khi bấm "Không giao được".
enum FailReason {
  noAnswer('Khách không nghe máy'),
  wrongAddress('Sai / không tìm thấy địa chỉ'),
  rescheduled('Khách hẹn giao lại'),
  refused('Khách từ chối nhận');

  const FailReason(this.label);
  final String label;
}

/// Bằng chứng giao hàng (POD): ảnh + chữ ký + thời điểm.
class DeliveryProof {
  const DeliveryProof({
    required this.at,
    this.photoPath,
    this.signature,
    this.failReason,
    this.location,
  });

  final DateTime at;
  final String? photoPath;
  final Uint8List? signature;
  final FailReason? failReason;

  /// Vị trí tài xế lúc xác nhận — để đối soát khi khách khiếu nại.
  final LatLng? location;
}

class Order {
  const Order({
    required this.id,
    required this.code,
    required this.customerName,
    required this.phone,
    required this.address,
    required this.location,
    required this.codAmount,
    this.note,
    this.dueBy,
    this.status = OrderStatus.pending,
    this.proof,
  });

  final String id;
  final String code;
  final String customerName;
  final String phone;
  final String address;
  final LatLng location;

  /// Tiền thu hộ (COD), 0 = đã thanh toán trước.
  final int codAmount;
  final String? note;

  /// Khách yêu cầu giao trước giờ này (null = trong ngày).
  final DateTime? dueBy;
  final OrderStatus status;
  final DeliveryProof? proof;

  bool get isPending => status == OrderStatus.pending;

  /// Dời đơn sang toạ độ khác (dữ liệu demo theo vị trí tài xế).
  Order moveTo(LatLng to) => Order(
    id: id,
    code: code,
    customerName: customerName,
    phone: phone,
    address: address,
    location: to,
    codAmount: codAmount,
    note: note,
    dueBy: dueBy,
    status: status,
    proof: proof,
  );

  Order withAddress(String a) => Order(
    id: id,
    code: code,
    customerName: customerName,
    phone: phone,
    address: a,
    location: location,
    codAmount: codAmount,
    note: note,
    dueBy: dueBy,
    status: status,
    proof: proof,
  );

  Order copyWith({OrderStatus? status, DeliveryProof? proof}) => Order(
    id: id,
    code: code,
    customerName: customerName,
    phone: phone,
    address: address,
    location: location,
    codAmount: codAmount,
    note: note,
    dueBy: dueBy,
    status: status ?? this.status,
    proof: proof ?? this.proof,
  );
}

/// Kho xuất phát (và quay về cuối ngày).
class Depot {
  const Depot({required this.name, required this.location});
  final String name;
  final LatLng location;
}
