import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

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

  @override
  MyLocation build() {
    ref.onDispose(() {
      _sub?.cancel();
      _serviceSub?.cancel();
    });
    return const MyLocation();
  }

  /// Xin quyền + bật theo dõi. Gọi lại được (vd sau khi người dùng bật GPS).
  Future<void> start() async {
    if (state.status == LocationStatus.asking) return;
    state = state.copyWith(status: LocationStatus.asking);

    _serviceSub ??= Geolocator.getServiceStatusStream().listen((s) {
      if (s == ServiceStatus.enabled) start();
    });

    if (!await Geolocator.isLocationServiceEnabled()) {
      state = state.copyWith(status: LocationStatus.serviceOff);
      return;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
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

  /// Mở đúng chỗ cần bật trong Cài đặt.
  Future<void> openSettings() => state.status == LocationStatus.serviceOff
      ? Geolocator.openLocationSettings()
      : Geolocator.openAppSettings();

  void _apply(Position p) {
    state = state.copyWith(
      status: LocationStatus.ok,
      position: LatLng(p.latitude, p.longitude),
      heading: p.heading >= 0 && p.speed > 0.5 ? p.heading : state.heading,
      accuracyM: p.accuracy,
    );
  }
}
