# GoRoute — Công nghệ sử dụng

Tài liệu nội bộ để đọc / ôn khi phỏng vấn (không gửi kèm hướng dẫn cho nhà tuyển dụng).

## Nền tảng

| Hạng mục | Dùng gì | Ghi chú |
|---|---|---|
| Framework | Flutter 3.47.9 (Dart 3.13) | Một mã nguồn chạy Android + iOS. Cố định phiên bản bằng `fvm` (`.fvmrc`) |
| Android build | Gradle 9.3.1, AGP 9.1.0, Kotlin 2.4.0 | Tạm giữ `android.newDsl=false`, `android.builtInKotlin=false` vì vài plugin chưa theo kịp AGP 9 |
| iOS build | CocoaPods | |

## Kiến trúc & quản lý trạng thái

| Hạng mục | Dùng gì | Ghi chú |
|---|---|---|
| State + DI | Riverpod 3 (sinh code bằng `riverpod_generator` + `build_runner`) | Mỗi phần một notifier: đơn hàng, dẫn đường, vị trí, kiểu bản đồ, địa điểm đã lưu, trạng thái mạng |
| State trong widget | `flutter_hooks` + `hooks_riverpod` | |
| Cấu trúc thư mục | Theo tính năng: `features/delivery/{models, services, providers, widgets}`, phần dùng chung ở `core/` | |

## Bản đồ & vị trí

| Hạng mục | Dùng gì | Ghi chú |
|---|---|---|
| Vẽ bản đồ | `flutter_map` 8 + `latlong2` | Ô bản đồ OpenStreetMap, Esri (vệ tinh), OpenTopoMap; kiểu Ban đêm tự làm bằng `ColorFilter` |
| Bản đồ nét | `retinaMode` | Màn mật độ cao tải ô ở mức zoom kế tiếp rồi thu lại |
| Mượt khi zoom/kéo | `TileUpdateTransformers.throttle` + hiện ô không hiệu ứng | Giảm việc nạp ô mỗi khung hình |
| GPS | `geolocator` | Theo dõi vị trí liên tục, xin quyền; tự đếm số lần từ chối để mở Cài đặt khi bị chặn hẳn |
| Bật định vị trong app | `location` | Hộp thoại "Bật vị trí?" của Google Play Services (Android) |

## Tối ưu tuyến & dẫn đường

| Hạng mục | Dùng gì | Ghi chú |
|---|---|---|
| Tối ưu thứ tự giao | OSRM `/trip` (bài toán người giao hàng – TSP) | Mất mạng thì tự tính trong máy: láng giềng gần nhất + 2-opt |
| Chỉ đường từng chỗ rẽ | OSRM `/route` (`steps=true`) | Câu chỉ dẫn tiếng Việt tự dựng từ `maneuver` |
| Bám tuyến | Tự viết `advanceAlong` | Chỉ đi tới, chiếu vị trí lên từng đoạn — không bị "ăn" góc rẽ / nhảy sang chiều về ở chỗ quay đầu |
| Lệch tuyến | Tự tính lại đường khi lệch > 60 m | |
| Tới nơi | GPS thật: còn ≤ 15 m theo tuyến (hoặc ≤ 30 m tới nhà và ≤ 25 m tuyến); chạy thử: hết tuyến | |
| Giọng đọc | `flutter_tts` | Ưu tiên engine Google, tự chọn giọng vi-VN tốt nhất trên máy |

## Địa điểm & tìm kiếm

| Hạng mục | Dùng gì | Ghi chú |
|---|---|---|
| Tìm địa điểm / đổi toạ độ ra địa chỉ | Nominatim (OpenStreetMap) | Miễn phí, giới hạn ~1 yêu cầu/giây; số nhà VN chưa đủ. Làm thật thay bằng Goong / Vietmap / Google Places (chỉ sửa `place_service.dart`) |
| Tìm đơn không dấu | Tự viết `foldVietnamese` | "lang ha" ra "Láng Hạ" |
| Địa điểm đã lưu | `shared_preferences` (JSON) | 8 biểu tượng, giữ lại sau khi tắt app |

## Giao hàng

| Hạng mục | Dùng gì |
|---|---|
| Ảnh bằng chứng | `image_picker` (chụp hoặc chọn thư viện) |
| Chữ ký | `signature` |
| Gọi khách | `url_launcher` |
| Báo mất mạng | `connectivity_plus` |

## Giao diện & hiệu năng

| Hạng mục | Dùng gì |
|---|---|
| Thiết kế | Material 3, font Be Vietnam Pro (`google_fonts`) |
| Hiệu ứng | `flutter_animate` |
| Hình minh hoạ, ghim, la bàn | `CustomPaint` tự vẽ |
| Xe chạy mượt | `Ticker` mỗi khung hình nội suy vị trí giữa các lần GPS báo; hướng xe xoay dần |
| Camera "bay tới" | `AnimationController` tự viết (thu nhỏ giữa đường rồi phóng to) |
| Tránh vẽ lại thừa | `ValueListenableBuilder`, `select` của Riverpod |
| Splash, icon | `flutter_native_splash`, `flutter_launcher_icons` |
| Định dạng tiền / giờ | `intl`, `flutter_localizations` |

## Kiểm thử

- `flutter_test`: test bộ tối ưu tuyến offline và thuật toán bám tuyến (góc rẽ, quay đầu).

## Dữ liệu

- Đơn hàng là dữ liệu giả trong máy (`mock_orders.dart`, 6 đơn quanh Cầu Giấy – Ba Đình – Đống Đa). Ở xa Hà Nội > 30 km thì đơn tự dời tới quanh vị trí người dùng.
- Nối backend thật: thay `mock_orders.dart` bằng API.

## Nếu bị hỏi "đơn mới về máy tài xế bằng gì?"

- Có backend riêng: **FCM/APNs** đánh thức khi app ở nền + **WebSocket** (hoặc MQTT) nhận đơn và gửi vị trí theo thời gian thực khi app mở; mất kết nối thì tải lại đơn qua REST.
- Không có backend: **Firebase** — Firestore lắng nghe đơn, FCM đẩy thông báo, Cloud Functions tự gửi thông báo khi có đơn mới; vị trí tài xế ghi vào Realtime Database. Thay thế: Supabase (Postgres + Realtime).
