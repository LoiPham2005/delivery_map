# Delivery Map

App Flutter cho tài xế giao hàng: xem đơn trên bản đồ, tự sắp tuyến tối ưu, chạy theo tuyến, xác nhận giao bằng ảnh + chữ ký, báo cáo cuối ngày.

## Tính năng

- **Bản đồ đơn trong ngày** — `flutter_map` + tile OpenStreetMap (không cần API key).
- **Tối ưu tuyến** — gọi OSRM `/trip` (bài toán TSP trên mạng đường thật), kho là điểm đầu và cuối.
  So sánh với đi theo thứ tự tạo đơn (OSRM `/route`) để hiện % quãng đường tiết kiệm.
  Mất mạng → tự tính offline: láng giềng gần nhất + 2-opt.
- **ETA từng điểm** (thời gian chạy + 4 phút dừng mỗi điểm), cảnh báo đơn có thể trễ giờ hẹn.
- **Chạy theo tuyến** — GPS thật (`geolocator`) hoặc giả lập xe chạy dọc tuyến (tua x1–x60) để demo.
  Camera bám xe, đường đã đi tô xám.
- **Geofence** — vào bán kính 60 m quanh điểm giao → rung máy + thẻ "Đã tới".
- **Bằng chứng giao hàng (POD)** — ảnh (camera, máy ảo thì chọn từ thư viện) + chữ ký khách + vị trí lúc xác nhận.
  Xác nhận khi đứng cách địa chỉ > 200 m → cảnh báo, vị trí vẫn được lưu để đối soát.
- **Không giao được** — chọn lý do (không nghe máy, sai địa chỉ, hẹn lại, từ chối).
- **Báo cáo cuối ngày** — số đơn thành công/thất bại, tiền COD đã thu, quãng đường, thời gian.

## Kiến trúc

```
lib/
  core/            geo (khoảng cách, hướng, nội suy), format (tiền, giờ)
  features/delivery/
    models/        Order, DeliveryProof, RoutePlan
    services/      RoutingService (OSRM + offline), mock_orders
    providers/     DeliveryNotifier (đơn, tuyến, giai đoạn), TrackingNotifier (vị trí, giả lập, geofence)
    widgets/       RoutePanel, OrderDetailSheet, map_markers
    delivery_map_page, confirm_delivery_page, summary_page
```

State + DI bằng Riverpod 3 (codegen) + flutter_hooks. Dữ liệu đơn là dữ liệu giả trong máy (12 đơn quanh Cầu Giấy – Ba Đình – Đống Đa); thay `mock_orders.dart` bằng API là chạy với backend thật.

## Chạy

```bash
flutter pub get
dart run build_runner build -d
flutter run
flutter test
```
