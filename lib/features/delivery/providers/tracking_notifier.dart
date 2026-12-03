import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/geo.dart';
import '../models/route_plan.dart';
import 'delivery_notifier.dart';

part 'tracking_notifier.g.dart';

/// Nguồn vị trí: GPS thật của máy, hoặc giả lập xe chạy dọc tuyến (để demo).
enum TrackingSource { simulated, gps }

/// Bán kính coi là "đã tới nơi" (geofence).
const arrivalRadiusM = 60.0;

class TrackingState {
  const TrackingState({
    this.source = TrackingSource.simulated,
    this.position,
    this.heading = 0,
    this.paused = false,
    this.speedFactor = 5,
    this.progressIndex = 0,
    this.drivenM = 0,
    this.arrivedOrderId,
    this.error,
  });

  final TrackingSource source;
  final LatLng? position;
  final double heading;
  final bool paused;

  /// Giả lập: tua nhanh x lần so với tốc độ thật.
  final int speedFactor;

  /// Giả lập: đã đi tới điểm thứ mấy của `plan.geometry` (để tô phần đã đi).
  final int progressIndex;
  final double drivenM;

  /// Đơn mà xe đang đứng trong vùng geofence, chờ tài xế xác nhận.
  final String? arrivedOrderId;
  final String? error;

  TrackingState copyWith({
    TrackingSource? source,
    LatLng? position,
    double? heading,
    bool? paused,
    int? speedFactor,
    int? progressIndex,
    double? drivenM,
    String? Function()? arrivedOrderId,
    String? Function()? error,
  }) => TrackingState(
    source: source ?? this.source,
    position: position ?? this.position,
    heading: heading ?? this.heading,
    paused: paused ?? this.paused,
    speedFactor: speedFactor ?? this.speedFactor,
    progressIndex: progressIndex ?? this.progressIndex,
    drivenM: drivenM ?? this.drivenM,
    arrivedOrderId: arrivedOrderId != null
        ? arrivedOrderId()
        : this.arrivedOrderId,
    error: error != null ? error() : this.error,
  );
}

@Riverpod(keepAlive: true)
class TrackingNotifier extends _$TrackingNotifier {
  static const _tick = Duration(milliseconds: 100);

  /// Tốc độ xe máy trung bình nội thành.
  static const _baseSpeedMps = 28 / 3.6;

  Timer? _timer;
  StreamSubscription<Position>? _gpsSub;

  // Vị trí giả lập: đang ở đoạn [_seg] → [_seg+1], đã đi được tỉ lệ [_t] của đoạn.
  int _seg = 0;
  double _t = 0;

  @override
  TrackingState build() {
    ref.onDispose(_stopAll);
    return TrackingState(position: ref.read(deliveryProvider).depot.location);
  }

  // ---------------- Điều khiển ----------------

  Future<void> start(TrackingSource source) async {
    _stopAll();
    _seg = 0;
    _t = 0;
    state = TrackingState(
      source: source,
      position: ref.read(deliveryProvider).depot.location,
      speedFactor: state.speedFactor,
    );
    if (source == TrackingSource.simulated) {
      _timer = Timer.periodic(_tick, (_) => _simulateStep());
    } else {
      await _startGps();
    }
  }

  void togglePause() => state = state.copyWith(paused: !state.paused);

  void setSpeed(int factor) => state = state.copyWith(speedFactor: factor);

  void stop() {
    _stopAll();
    state = TrackingState(
      position: ref.read(deliveryProvider).depot.location,
      speedFactor: state.speedFactor,
    );
  }

  /// Gọi sau khi tài xế xác nhận/báo lỗi đơn đang đứng → xe chạy tiếp.
  void leaveStop() => state = state.copyWith(arrivedOrderId: () => null);

  void _stopAll() {
    _timer?.cancel();
    _timer = null;
    _gpsSub?.cancel();
    _gpsSub = null;
  }

  // ---------------- Giả lập ----------------

  void _simulateStep() {
    final delivery = ref.read(deliveryProvider);
    final plan = delivery.plan;
    if (plan == null || plan.geometry.length < 2) return;
    if (state.paused || state.arrivedOrderId != null) return;

    final stopAt = _nextStopIndex(delivery, plan);
    var remaining =
        _baseSpeedMps * state.speedFactor * _tick.inMilliseconds / 1000;
    var driven = 0.0;
    final geo = plan.geometry;

    while (remaining > 0 && _seg < geo.length - 1) {
      // Chạm điểm dừng kế tiếp → dừng lại đúng ở đó.
      if (stopAt != null && _seg >= stopAt.index) break;
      final a = geo[_seg], b = geo[_seg + 1];
      final segLen = metersBetween(a, b);
      final left = segLen * (1 - _t);
      if (segLen == 0 || remaining >= left) {
        remaining -= left;
        driven += left;
        _seg++;
        _t = 0;
      } else {
        _t += remaining / segLen;
        driven += remaining;
        remaining = 0;
      }
    }

    final atEnd = _seg >= geo.length - 1;
    final pos = atEnd ? geo.last : lerp(geo[_seg], geo[_seg + 1], _t);
    final heading = atEnd
        ? state.heading
        : bearingBetween(geo[_seg], geo[_seg + 1]);
    final arrived = stopAt != null && _seg >= stopAt.index
        ? stopAt.orderId
        : null;

    state = state.copyWith(
      position: pos,
      heading: heading,
      progressIndex: _seg,
      drivenM: state.drivenM + driven,
      arrivedOrderId: () => arrived,
    );

    if (atEnd && delivery.pendingCount == 0) {
      _stopAll();
      ref.read(deliveryProvider.notifier).finish();
    }
  }

  /// Điểm dừng chưa giao gần nhất phía trước xe (bỏ qua điểm đã chạy qua).
  ({int index, String orderId})? _nextStopIndex(
    DeliveryState delivery,
    RoutePlan plan,
  ) {
    final pending = {
      for (final o in delivery.orders)
        if (o.isPending) o.id,
    };
    for (var i = 0; i < plan.orderIds.length; i++) {
      final idx = plan.stopGeometryIndex[i];
      if (pending.contains(plan.orderIds[i]) && idx >= _seg) {
        return (index: idx, orderId: plan.orderIds[i]);
      }
    }
    return null;
  }

  // ---------------- GPS thật ----------------

  Future<void> _startGps() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      state = state.copyWith(error: () => 'Chưa bật định vị trên máy');
      return;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied ||
        perm == LocationPermission.deniedForever) {
      state = state.copyWith(error: () => 'Chưa cấp quyền vị trí cho app');
      return;
    }
    _gpsSub =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            distanceFilter: 5,
          ),
        ).listen(
          _onGps,
          onError: (Object e) =>
              state = state.copyWith(error: () => 'Lỗi GPS: $e'),
        );
  }

  void _onGps(Position p) {
    final pos = LatLng(p.latitude, p.longitude);
    final prev = state.position;
    final delivery = ref.read(deliveryProvider);

    // Geofence: vào trong bán kính của đơn chưa giao nào thì báo đã tới.
    String? arrived = state.arrivedOrderId;
    if (arrived == null) {
      for (final o in delivery.orders) {
        if (o.isPending && metersBetween(pos, o.location) <= arrivalRadiusM) {
          arrived = o.id;
          break;
        }
      }
    }
    final plan = delivery.plan;
    state = state.copyWith(
      position: pos,
      heading: p.heading >= 0 ? p.heading : state.heading,
      drivenM: state.drivenM + (prev == null ? 0 : metersBetween(prev, pos)),
      progressIndex: plan == null || plan.geometry.isEmpty
          ? 0
          : nearestIndex(plan.geometry, pos, from: state.progressIndex),
      arrivedOrderId: () => arrived,
      error: () => null,
    );

    if (delivery.pendingCount == 0 &&
        metersBetween(pos, delivery.depot.location) <= arrivalRadiusM) {
      ref.read(deliveryProvider.notifier).finish();
    }
  }
}
