import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:latlong2/latlong.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/geo.dart';
import '../../../core/location.dart';
import '../models/nav_route.dart';
import '../services/routing_service.dart';
import 'delivery_notifier.dart';

part 'navigation_notifier.g.dart';

/// Bán kính coi là "đã tới nơi".
const arrivalRadiusM = 50.0;

/// Lệch khỏi đường quá mức này → tính lại đường.
const _offRouteM = 60.0;

enum NavMode {
  /// Chưa chọn đơn nào.
  idle,

  /// Đã chọn đơn: xem trước đường đi + thời gian (như Google Maps trước khi bấm "Bắt đầu").
  preview,

  /// Đang dẫn đường từng bước.
  navigating,

  /// Đã tới điểm giao, chờ xác nhận.
  arrived,
}

class NavState {
  const NavState({
    this.mode = NavMode.idle,
    this.orderId,
    this.route,
    this.loading = false,
    this.stepIndex = 0,
    this.remainingM = 0,
    this.remainingS = 0,
    this.toStepM = 0,
    this.simulating = false,
    this.simPosition,
    this.simHeading = 0,
    this.drivenM = 0,
  });

  final NavMode mode;
  final String? orderId;
  final NavRoute? route;
  final bool loading;

  /// Bước rẽ SẮP TỚI (chỉ số trong `route.steps`).
  final int stepIndex;
  final double remainingM;
  final double remainingS;

  /// Còn bao xa tới chỗ rẽ sắp tới.
  final double toStepM;

  /// Demo: xe tự chạy dọc đường (cho máy ảo / phỏng vấn).
  final bool simulating;
  final LatLng? simPosition;
  final double simHeading;

  /// Tổng quãng đường đã chạy trong ngày.
  final double drivenM;

  NavStep? get nextStep {
    final steps = route?.steps;
    if (steps == null || steps.isEmpty) return null;
    return steps[stepIndex.clamp(0, steps.length - 1)];
  }

  NavState copyWith({
    NavMode? mode,
    String? Function()? orderId,
    NavRoute? Function()? route,
    bool? loading,
    int? stepIndex,
    double? remainingM,
    double? remainingS,
    double? toStepM,
    bool? simulating,
    LatLng? Function()? simPosition,
    double? simHeading,
    double? drivenM,
  }) => NavState(
    mode: mode ?? this.mode,
    orderId: orderId != null ? orderId() : this.orderId,
    route: route != null ? route() : this.route,
    loading: loading ?? this.loading,
    stepIndex: stepIndex ?? this.stepIndex,
    remainingM: remainingM ?? this.remainingM,
    remainingS: remainingS ?? this.remainingS,
    toStepM: toStepM ?? this.toStepM,
    simulating: simulating ?? this.simulating,
    simPosition: simPosition != null ? simPosition() : this.simPosition,
    simHeading: simHeading ?? this.simHeading,
    drivenM: drivenM ?? this.drivenM,
  );
}

@Riverpod(keepAlive: true)
class NavigationNotifier extends _$NavigationNotifier {
  static const _tick = Duration(milliseconds: 100);

  /// Tốc độ xe chạy giả lập (đã tua nhanh để demo).
  static const _simSpeedMps = 80 / 3.6;

  final _tts = FlutterTts();
  Timer? _simTimer;
  LatLng? _lastPos;
  DateTime _lastReroute = DateTime(0);
  int _spokenStep = -1;
  bool _spokenSoon = false;

  // Giả lập: đang ở đoạn [_seg] → [_seg+1], tỉ lệ [_t].
  int _seg = 0;
  double _t = 0;

  @override
  NavState build() {
    ref.onDispose(() => _simTimer?.cancel());
    _tts
      ..setLanguage('vi-VN')
      ..setSpeechRate(0.5);
    ref.listen(myLocationProvider, (_, loc) {
      if (!state.simulating && loc.position != null) {
        _onPosition(loc.position!);
      }
    });
    return const NavState();
  }

  /// Vị trí dùng để chỉ đường: xe giả lập nếu đang demo, không thì GPS thật.
  LatLng? get currentPosition => state.simulating
      ? state.simPosition
      : ref.read(myLocationProvider).position;

  /// Chọn 1 đơn → xem trước đường đi từ chỗ đang đứng.
  Future<void> preview(String orderId) async {
    _stopSim();
    state = state.copyWith(
      mode: NavMode.preview,
      orderId: () => orderId,
      route: () => null,
      loading: true,
      simulating: false,
      simPosition: () => null,
    );
    final route = await _fetchRoute(orderId);
    if (state.orderId != orderId) return; // đã chọn đơn khác
    state = state.copyWith(
      route: () => route,
      loading: false,
      remainingM: route?.distanceM ?? 0,
      remainingS: route?.durationS ?? 0,
    );
  }

  /// Bấm "Bắt đầu". [simulate] = cho xe tự chạy (demo trên máy ảo).
  Future<void> start({bool simulate = false}) async {
    if (state.route == null || state.orderId == null) return;
    ref.read(deliveryProvider.notifier).markStarted();
    _spokenStep = -1;
    _spokenSoon = false;
    state = state.copyWith(mode: NavMode.navigating, stepIndex: 1);
    if (simulate) {
      _startSim();
    } else {
      final pos = ref.read(myLocationProvider).position;
      if (pos != null) _onPosition(pos);
    }
    _speakStep();
  }

  void toggleSimulation() {
    if (state.simulating) {
      _stopSim();
      state = state.copyWith(simulating: false, simPosition: () => null);
    } else {
      _startSim();
    }
  }

  /// Thoát chỉ đường / bỏ chọn đơn.
  void close() {
    _stopSim();
    _tts.stop();
    state = NavState(drivenM: state.drivenM);
  }

  void reset() {
    close();
    state = const NavState();
  }

  // ---------------- Theo dõi vị trí ----------------

  void _onPosition(LatLng pos) {
    final prev = _lastPos;
    _lastPos = pos;
    if (state.mode != NavMode.navigating) return;
    final route = state.route;
    if (route == null) return;

    final driven = prev == null ? 0.0 : metersBetween(prev, pos);
    final order = ref
        .read(deliveryProvider)
        .orders
        .firstWhere((o) => o.id == state.orderId);

    // Tới nơi.
    if (metersBetween(pos, order.location) <= arrivalRadiusM ||
        metersBetween(pos, route.geometry.last) <= 25) {
      _stopSim();
      state = state.copyWith(
        mode: NavMode.arrived,
        drivenM: state.drivenM + driven,
        remainingM: 0,
        remainingS: 0,
      );
      _speak('Bạn đã đến nơi. ${order.customerName}');
      return;
    }

    // Còn bao xa: tìm điểm gần nhất trên đường, cộng phần còn lại.
    final idx = nearestIndex(route.geometry, pos);
    final offBy = metersBetween(route.geometry[idx], pos);
    if (offBy > _offRouteM && !state.simulating) {
      _reroute();
    }
    final remaining =
        metersBetween(pos, route.geometry[idx]) +
        polylineLength(route.geometry.sublist(idx));

    // Bước rẽ kế: bỏ qua những chỗ rẽ đã đi qua (≤ 20 m hoặc nằm sau lưng).
    var step = state.stepIndex.clamp(0, route.steps.length - 1);
    while (step < route.steps.length - 1 &&
        (metersBetween(pos, route.steps[step].location) < 20 ||
            nearestIndex(route.geometry, route.steps[step].location) < idx)) {
      step++;
    }
    final toStep = metersBetween(pos, route.steps[step].location);
    final ratio = route.distanceM == 0 ? 0 : remaining / route.distanceM;

    state = state.copyWith(
      stepIndex: step,
      toStepM: toStep,
      remainingM: remaining,
      remainingS: route.durationS * ratio,
      drivenM: state.drivenM + driven,
    );

    if (step != _spokenStep) {
      _spokenSoon = false;
      _speakStep();
    } else if (!_spokenSoon && toStep < 150 && toStep > 30) {
      _spokenSoon = true;
      _speak('Còn ${toStep.round()} mét, ${route.steps[step].instruction}');
    }
  }

  Future<void> _reroute() async {
    if (DateTime.now().difference(_lastReroute).inSeconds < 10) return;
    _lastReroute = DateTime.now();
    final id = state.orderId;
    if (id == null) return;
    final route = await _fetchRoute(id);
    if (route == null || state.orderId != id) return;
    _speak('Đang tính lại đường');
    state = state.copyWith(route: () => route, stepIndex: 1);
  }

  Future<NavRoute?> _fetchRoute(String orderId) async {
    final d = ref.read(deliveryProvider);
    final order = d.orders.firstWhere((o) => o.id == orderId);
    final from = currentPosition ?? d.origin;
    return ref.read(routingServiceProvider).directions(from, order.location);
  }

  // ---------------- Giọng nói ----------------

  void _speakStep() {
    final step = state.nextStep;
    if (step == null) return;
    _spokenStep = state.stepIndex;
    final dist = state.toStepM;
    _speak(
      dist > 40
          ? 'Đi tiếp ${formatKm(dist)}, sau đó ${step.instruction.toLowerCase()}'
          : step.instruction,
    );
  }

  void _speak(String text) {
    _tts.stop();
    final spoken = text
        .replaceAllMapped(
          RegExp(r'(\d) km(?=[\s,.]|$)'),
          (m) => '${m[1]} ki lô mét',
        )
        .replaceAllMapped(RegExp(r'(\d) m(?=[\s,.]|$)'), (m) => '${m[1]} mét');
    _tts.speak(spoken);
  }

  // ---------------- Giả lập ----------------

  void _startSim() {
    final geo = state.route?.geometry;
    if (geo == null || geo.length < 2) return;
    _seg = 0;
    _t = 0;
    _lastPos = geo.first;
    state = state.copyWith(simulating: true, simPosition: () => geo.first);
    _simTimer?.cancel();
    _simTimer = Timer.periodic(_tick, (_) => _simStep());
  }

  void _stopSim() {
    _simTimer?.cancel();
    _simTimer = null;
  }

  void _simStep() {
    final geo = state.route?.geometry;
    if (geo == null || state.mode != NavMode.navigating) return _stopSim();
    var left = _simSpeedMps * _tick.inMilliseconds / 1000;
    while (left > 0 && _seg < geo.length - 1) {
      final len = metersBetween(geo[_seg], geo[_seg + 1]);
      final rest = len * (1 - _t);
      if (len == 0 || left >= rest) {
        left -= rest;
        _seg++;
        _t = 0;
      } else {
        _t += left / len;
        left = 0;
      }
    }
    final end = _seg >= geo.length - 1;
    final pos = end ? geo.last : lerp(geo[_seg], geo[_seg + 1], _t);
    state = state.copyWith(
      simPosition: () => pos,
      simHeading: end
          ? state.simHeading
          : bearingBetween(geo[_seg], geo[_seg + 1]),
    );
    _onPosition(pos);
  }
}
