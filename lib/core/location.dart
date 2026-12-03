import 'dart:async';

import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:location/location.dart' as gms;
import 'package:latlong2/latlong.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'location.g.dart';

enum LocationStatus { idle, asking, ok, serviceOff, denied, deniedForever }

class MyLocation {
  const MyLocation({
    this.status = LocationStatus.idle,
    this.position,
    this.heading = 0,
    this.accuracyM = 0,
  });

  final LocationStatus status;
  final LatLng? position;
  final double heading;
  final double accuracyM;

  bool get ready => status == LocationStatus.ok && position != null;

  MyLocation copyWith({
    LocationStatus? status,
    LatLng? position,
    double? heading,
    double? accuracyM,
  }) => MyLocation(
    status: status ?? this.status,
    position: position ?? this.position,
    heading: heading ?? this.heading,
    accuracyM: accuracyM ?? this.accuracyM,
  );
}

/// Vị trí thật của máy — xin quyền như Google Maps, rồi theo dõi liên tục.
@Riverpod(keepAlive: true)
class MyLocationNotifier extends _$MyLocationNotifier {
  StreamSubscription<Position>? _sub;
  StreamSubscription<ServiceStatus>? _serviceSub;
  static const _deniedCountKey = 'location_denied_count';

  @override
  MyLocation build() {
    ref.onDispose(() {
      _sub?.cancel();
      _serviceSub?.cancel();
    });
    return const MyLocation();
  }

  /// Xin quyền + bật theo dõi. Gọi lại được (vd sau khi người dùng bật GPS).
  ///
  /// [askService]: định vị đang tắt thì hiện hộp thoại "Bật vị trí?" NGAY TRONG APP
  /// (Android, qua Google Play Services) — như Google Maps, không phải sang Cài đặt.
  /// [askPermission]: được phép hiện hộp thoại xin quyền.
  ///
  /// Cả hai PHẢI tắt khi gọi lúc app vừa quay lại: hộp thoại hệ thống che app → đóng
  /// thì app "quay lại" → lại hỏi → … vòng lặp vô tận (Android từ lần từ chối thứ 2
  /// không hiện hộp thoại nữa nhưng vẫn mở/đóng màn xin quyền ngầm → app giật liên tục).
  Future<void> start({
    bool askService = true,
    bool askPermission = true,
  }) async {
    if (state.status == LocationStatus.asking) return;
    state = state.copyWith(status: LocationStatus.asking);

    _serviceSub ??= Geolocator.getServiceStatusStream().listen((s) {
      if (s == ServiceStatus.enabled) start();
    });

    if (!await Geolocator.isLocationServiceEnabled()) {
      final turnedOn = askService && await _askTurnOnService();
      if (!turnedOn) {
        state = state.copyWith(status: LocationStatus.serviceOff);
        return;
      }
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied && askPermission) {
      perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied) {
        // Android 11+: từ chối lần 2 = "Không hỏi lại", nhưng thư viện vẫn báo `denied`
        // (không phải `deniedForever`) → tự đếm, đủ 2 lần thì coi như bị chặn hẳn.
        final prefs = await SharedPreferences.getInstance();
        final n = (prefs.getInt(_deniedCountKey) ?? 0) + 1;
        await prefs.setInt(_deniedCountKey, n);
        if (Platform.isAndroid && n >= 2) {
          perm = LocationPermission.deniedForever;
        }
      }
    } else if (perm == LocationPermission.denied && Platform.isAndroid) {
      final prefs = await SharedPreferences.getInstance();
      if ((prefs.getInt(_deniedCountKey) ?? 0) >= 2) {
        perm = LocationPermission.deniedForever;
      }
    }
    if (perm == LocationPermission.deniedForever) {
      state = state.copyWith(status: LocationStatus.deniedForever);
      return;
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.unableToDetermine) {
      state = state.copyWith(status: LocationStatus.denied);
      return;
    }

    state = state.copyWith(status: LocationStatus.ok);
    unawaited(
      SharedPreferences.getInstance().then((p) => p.remove(_deniedCountKey)),
    );
    // Có ngay vị trí gần nhất để vẽ chấm xanh, không phải chờ GPS bắt sóng.
    final last = await Geolocator.getLastKnownPosition();
    if (last != null) _apply(last);

    await _sub?.cancel();
    _sub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 3,
      ),
    ).listen(_apply, onError: (_) {});
  }

  /// Người dùng quay lại app (vd từ Cài đặt) → kiểm tra lại, có quyền là chạy luôn.
  Future<void> recheck() async {
    if (state.status == LocationStatus.ok ||
        state.status == LocationStatus.asking) {
      return;
    }
    // Chỉ KIỂM TRA (đã bật trong Cài đặt chưa), không hỏi lại.
    await start(askService: false, askPermission: false);
  }

  /// Nút "Bật" trên thanh nhắc.
  Future<void> fix() async {
    switch (state.status) {
      case LocationStatus.serviceOff:
        // Android: hộp thoại trong app; iOS không có → mở Cài đặt.
        if (Platform.isAndroid) {
          await start();
        } else {
          await Geolocator.openLocationSettings();
        }
      case LocationStatus.denied:
        // Xin lại; nếu vừa thành "bị chặn hẳn" (từ chối lần 2) thì mở luôn Cài đặt
        // của app. Quay lại app thì [recheck] tự bắt quyền mới.
        await start();
        if (state.status == LocationStatus.deniedForever) {
          await Geolocator.openAppSettings();
        }
      case LocationStatus.deniedForever:
        // Đã chọn "Không hỏi lại" → chỉ còn cách vào Cài đặt; quay lại app sẽ tự [recheck].
        await Geolocator.openAppSettings();
      default:
        await start();
    }
  }

  Future<bool> _askTurnOnService() async {
    if (!Platform.isAndroid) return false;
    try {
      return await gms.Location().requestService();
    } catch (_) {
      return false;
    }
  }

  void _apply(Position p) {
    state = state.copyWith(
      status: LocationStatus.ok,
      position: LatLng(p.latitude, p.longitude),
      heading: p.heading >= 0 && p.speed > 0.5 ? p.heading : state.heading,
      accuracyM: p.accuracy,
    );
  }
}
