# GoRoute

App Flutter dẫn đường cho tài xế giao hàng: xem đơn trên bản đồ, đi đơn gần nhất trước, dẫn đường bằng giọng nói tiếng Việt, xem kẹt xe thực tế, xác nhận giao bằng ảnh + chữ ký.

<p align="center">
  <img src="docs/play-store/screenshot-1.png" width="200">
  <img src="docs/play-store/screenshot-2.png" width="200">
  <img src="docs/play-store/screenshot-3.png" width="200">
</p>
<p align="center">
  <img src="docs/play-store/screenshot-4.png" width="200">
  <img src="docs/play-store/screenshot-5.png" width="200">
  <img src="docs/play-store/screenshot-6.png" width="200">
</p>

## Tính năng

- **Bản đồ đơn trong ngày:** `flutter_map` + OpenStreetMap / Esri vệ tinh / địa hình / ban đêm; la bàn, xoay bản đồ, nút zoom.
- **Đơn tiếp theo:** đơn gần vị trí GPS thật nhất, tính lại sau mỗi lần giao.
- **Dẫn đường:** OSRM `/route` từng chỗ rẽ; bám tuyến chỉ đi tới (không "ăn" góc rẽ / chỗ quay đầu); lệch > 60 m tự tính lại.
- **Giọng nói:** báo theo thời gian còn lại tới chỗ rẽ (như Google Maps), ưu tiên giọng Google tiếng Việt.
- **Giao thông thực tế (TomTom):** lớp mật độ xanh / vàng / đỏ trên bản đồ, khúc kẹt tô màu ngay trên tuyến đang đi.
- **Xác nhận giao hàng:** ảnh bắt buộc (chụp hoặc thư viện), chữ ký không bắt buộc, lưu thời gian + vị trí; báo không giao được kèm lý do.
- **Lưu trên máy:** kết quả giao hàng lưu SQLite, tắt app mở lại vẫn còn.
- **Địa điểm:** tìm mọi địa điểm (Nominatim), nhấn giữ bản đồ để chỉ đường, lưu địa điểm với biểu tượng.
- **Chạy thử:** xe giả lập chạy dọc tuyến, tua 1× / 2× / 4× để demo.
- **Báo cáo cuối ngày + chi tiết từng đơn** (ảnh, chữ ký, bản đồ vị trí xác nhận).

## Kiến trúc

```
lib/
  core/              geo, format, location, connectivity, map_style, traffic, app_constants
  features/delivery/
    models/          Order, DeliveryProof, RoutePlan, NavRoute, Place
    services/        routing (OSRM + offline), route_traffic (TomTom), voice_guide,
                     place (Nominatim), delivery_store (SQLite), mock_orders
    providers/       delivery, navigation, saved_places
    widgets/         bottom_cards, map_overlays, driver_layer, map_markers
```

State + DI bằng Riverpod 3 (codegen) + flutter_hooks. Đơn hàng là dữ liệu mẫu (`mock_orders.dart`); thay bằng API là chạy với backend thật.

## Chạy

```bash
fvm flutter pub get
fvm dart run build_runner build -d
fvm flutter run
fvm flutter test
```

Key TomTom ở `lib/core/app_constants.dart`.

Build release (cần `android/key.properties` + `android/upload-keystore.jks`, không có trong repo):

```bash
fvm flutter build appbundle --release
```
