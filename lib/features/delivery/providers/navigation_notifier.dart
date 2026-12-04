import 'dart:io';
import 'dart:async';

import 'package:flutter_tts/flutter_tts.dart';
import 'package:latlong2/latlong.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/geo.dart';
import '../../../core/location.dart';
import '../models/nav_route.dart';
import '../models/place.dart';
import '../services/routing_service.dart';
import '../services/voice_guide.dart';
import 'delivery_notifier.dart';

part 'navigation_notifier.g.dart';

/// Bán kính coi là "đã tới nơi".
const arrivalRadiusM = 30.0;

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
    this.place,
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
    this.simSpeed = 1,
  });

  final NavMode mode;
  final String? orderId;

  /// Đích là một địa điểm bất kỳ (nhấn giữ bản đồ / tìm kiếm / đã lưu), không phải đơn.
  final Place? place;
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

  /// Tua nhanh xe chạy thử: 1×, 2×, 4×.
  final int simSpeed;

  NavStep? get nextStep {
    final steps = route?.steps;
    if (steps == null || steps.isEmpty) return null;
    return steps[stepIndex.clamp(0, steps.length - 1)];
  }

  NavState copyWith({
    NavMode? mode,
    String? Function()? orderId,
    Place? Function()? place,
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
    int? simSpeed,
  }) => NavState(
    mode: mode ?? this.mode,
    orderId: orderId != null ? orderId() : this.orderId,
    place: place != null ? place() : this.place,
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
    simSpeed: simSpeed ?? this.simSpeed,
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
  final _guide = VoiceGuide();

  /// Hàng đợi câu đọc: câu mới CHỜ câu đang đọc xong (không cắt ngang).
  final _voiceQueue = <({String text, int? step})>[];
  bool _speaking = false;

  /// Tốc độ thật (m/s), làm mượt từ các lần GPS báo — để tính mốc báo theo thời gian.
  double _speedMps = 0;
  DateTime? _lastPosAt;
  int _routeIdx = 0;
  double _offM = 0;

  // Giả lập: đang ở đoạn [_seg] → [_seg+1], tỉ lệ [_t].
  int _seg = 0;
  double _t = 0;

  @override
  NavState build() {
    ref.onDispose(() => _simTimer?.cancel());
    _initTts();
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
      place: () => null,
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

  /// Chọn một địa điểm bất kỳ → xem trước đường đi tới đó.
  Future<void> previewPlace(Place place) async {
    _stopSim();
    state = state.copyWith(
      mode: NavMode.preview,
      orderId: () => null,
      place: () => place,
      route: () => null,
      loading: true,
      simulating: false,
      simPosition: () => null,
    );
    final route = await _routeTo(place.location);
    if (state.place?.location != place.location) return; // đã chọn chỗ khác
    state = state.copyWith(
      route: () => route,
      loading: false,
      remainingM: route?.distanceM ?? 0,
      remainingS: route?.durationS ?? 0,
    );
  }

  /// Cập nhật tên / trạng thái lưu của địa điểm đang chọn (vd vừa tra xong địa chỉ).
  void updatePlace(Place place) {
    if (state.place?.location != place.location) return;
    state = state.copyWith(place: () => place);
  }

  /// Bấm "Bắt đầu". [simulate] = cho xe tự chạy (demo trên máy ảo).
  Future<void> start({bool simulate = false}) async {
    final dest = _destination;
    if (state.route == null || dest == null) return;
    // Bấm "Bắt đầu" đi thật mà đường đang vẽ từ chỗ xe ảo → bỏ xe ảo, tính lại đường
    // từ GPS thật rồi mới dẫn đường (không bao giờ dẫn đường thật theo vị trí ảo).
    if (!simulate && state.simulating) {
      _stopSim();
      state = state.copyWith(
        simulating: false,
        simPosition: () => null,
        loading: true,
      );
      final route = await _routeTo(dest.location);
      if (route == null) {
        state = state.copyWith(loading: false);
        return;
      }
      state = state.copyWith(
        route: () => route,
        loading: false,
        remainingM: route.distanceM,
        remainingS: route.durationS,
      );
    }
    if (state.orderId != null) {
      ref.read(deliveryProvider.notifier).markStarted();
    }
    _guide.reset();
    _voiceQueue.clear();
    _routeIdx = 0;
    state = state.copyWith(mode: NavMode.navigating, stepIndex: 1);
    if (simulate) {
      _startSim();
    } else {
      final pos = ref.read(myLocationProvider).position;
      if (pos != null) _onPosition(pos);
    }
  }

  /// Đổi tốc độ tua của xe chạy thử: 1× → 2× → 4× → 1×.
  /// Không có 8×: xe qua chỗ rẽ nhanh hơn giọng đọc kịp đọc, câu nào cũng bị cắt.
  void cycleSimSpeed() {
    const speeds = [1, 2, 4];
    final i = speeds.indexOf(state.simSpeed);
    state = state.copyWith(simSpeed: speeds[(i + 1) % speeds.length]);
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
    _voiceQueue.clear();
    _guide.reset();
    _tts.stop();
    // Giữ mức tua nhanh đã chọn cho chuyến chạy thử sau.
    state = NavState(drivenM: state.drivenM, simSpeed: state.simSpeed);
  }

  void reset() {
    close();
    state = const NavState();
  }

  // ---------------- Theo dõi vị trí ----------------

  void _onPosition(LatLng pos) {
    final prev = _lastPos;
    _lastPos = pos;
    final now = DateTime.now();
    final lastAt = _lastPosAt;
    _lastPosAt = now;
    if (prev != null && lastAt != null) {
      final dt = now.difference(lastAt).inMilliseconds / 1000;
      if (dt > 0.05) {
        final v = metersBetween(prev, pos) / dt;
        _speedMps = _speedMps == 0 ? v : _speedMps * 0.7 + v * 0.3;
      }
    }
    if (state.mode != NavMode.navigating) return;
    final route = state.route;
    if (route == null) return;

    final driven = prev == null ? 0.0 : metersBetween(prev, pos);
    final dest = _destination;
    if (dest == null) return;

    // Còn bao xa: điểm gần nhất trên đường (chỉ dò TIẾN LÊN từ chỗ cũ) + phần còn lại.
    final idx = _advanceOnRoute(route.geometry, pos);
    if (_offM > _offRouteM && !state.simulating) {
      _reroute();
    }
    final remaining =
        metersBetween(pos, route.geometry[idx + 1]) +
        polylineLength(route.geometry.sublist(idx + 1));

    // Tới nơi: phải gần hết TUYẾN ĐƯỜNG. Trước đây chỉ cần cách nhà khách ≤ 50 m theo
    // đường chim bay → đường vòng qua sát nhà rồi mới quay lại là báo "đã đến" sớm.
    // Cách nhà ≤ 50 m chỉ được tính khi tuyến cũng còn rất ít (nhà lùi trong ngõ).
    final toOrder = metersBetween(pos, dest.location);
    // Chạy thử: xe giả chạy đúng trên đường, không sai số GPS → đi hết tuyến rồi mới
    // báo tới (dừng sớm 20–30 m trông như lệch khỏi điểm giao).
    final arrived = state.simulating
        ? remaining <= 3
        : remaining <= 15 || (toOrder <= arrivalRadiusM && remaining <= 25);
    if (arrived) {
      _stopSim();
      state = state.copyWith(
        mode: NavMode.arrived,
        drivenM: state.drivenM + driven,
        remainingM: 0,
        remainingS: 0,
      );
      _say('Bạn đã đến nơi', urgent: true);
      return;
    }

    // Bước rẽ kế: bỏ qua những chỗ rẽ đã đi qua (≤ 20 m hoặc nằm sau lưng).
    var step = state.stepIndex.clamp(0, route.steps.length - 1);
    while (step < route.steps.length - 1 &&
        (metersBetween(pos, route.steps[step].location) < 20 ||
            _stepIndexOnRoute(route, step) <= idx)) {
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

    // Chạy thử biết chính xác tốc độ; đi thật dùng tốc độ GPS đã làm mượt.
    final speed = state.simulating ? _simSpeedMps * state.simSpeed : _speedMps;
    final say = _guide.update(
      steps: route.steps,
      stepIndex: step,
      toStepM: toStep,
      speedMps: speed,
    );
    if (say != null) _say(say, step: step);
  }

  /// Chỗ rẽ [step] nằm ở điểm thứ mấy trên tuyến. Dò từ chỗ rẽ trước trở đi để không
  /// nhầm sang đoạn đường khác đi ngang qua đúng chỗ đó.
  int _stepIndexOnRoute(NavRoute route, int step) {
    final g = route.geometry;
    final loc = route.steps[step].location;
    var best = 0;
    var bestD = double.infinity;
    for (var i = 0; i < g.length; i++) {
      final d = metersBetween(g[i], loc);
      if (d < bestD - 0.5) {
        bestD = d;
        best = i;
      }
      if (bestD < 1) break; // điểm rẽ trùng đỉnh tuyến → lấy lần đầu gặp
    }
    return best;
  }

  /// Xe đang ở đoạn nào của tuyến — chỉ đi tới (xem [advanceAlong]).
  /// Lệch hẳn khỏi đường thì dò lại cả tuyến.
  int _advanceOnRoute(List<LatLng> g, LatLng p) {
    var r = advanceAlong(g, _routeIdx, p);
    if (r.offM > _offRouteM) r = advanceAlong(g, nearestSegment(g, p), p);
    _offM = r.offM;
    return _routeIdx = r.segment;
  }

  Future<void> _reroute() async {
    if (DateTime.now().difference(_lastReroute).inSeconds < 10) return;
    _lastReroute = DateTime.now();
    final dest = _destination;
    if (dest == null) return;
    final route = await _routeTo(dest.location);
    if (route == null || _destination?.location != dest.location) return;
    _voiceQueue.clear(); // câu của tuyến cũ không còn đúng
    _guide.reset();
    _say('Đang tính lại đường');
    _routeIdx = 0;
    state = state.copyWith(route: () => route, stepIndex: 1);
  }

  Future<NavRoute?> _fetchRoute(String orderId) async {
    final order = ref
        .read(deliveryProvider)
        .orders
        .firstWhere((o) => o.id == orderId);
    return _routeTo(order.location);
  }

  Future<NavRoute?> _routeTo(LatLng to) {
    final from = currentPosition ?? ref.read(deliveryProvider).origin;
    return ref.read(routingServiceProvider).directions(from, to);
  }

  /// Đích hiện tại: đơn đang chọn, hoặc địa điểm đang chọn.
  ({LatLng location, String name})? get _destination {
    final id = state.orderId;
    if (id != null) {
      final o = ref
          .read(deliveryProvider)
          .orders
          .where((e) => e.id == id)
          .firstOrNull;
      return o == null ? null : (location: o.location, name: o.customerName);
    }
    final p = state.place;
    return p == null ? null : (location: p.location, name: p.name);
  }

  // ---------------- Giọng nói ----------------

  /// Chọn giọng đọc tiếng Việt.
  ///
  /// Nhiều máy (vivo, Oppo, Xiaomi…) để mặc định engine đọc của hãng, không có tiếng
  /// Việt → đọc giọng Trung. Nên: ưu tiên engine Google, rồi chọn giọng vi-VN chất
  /// lượng cao nhất có trên máy.
  Future<void> _initTts() async {
    try {
      if (Platform.isAndroid) {
        final engines = (await _tts.getEngines as List?)?.cast<Object?>() ?? [];
        if (engines.contains(_googleTts)) await _tts.setEngine(_googleTts);
      }
      await _tts.setLanguage('vi-VN');
      await _tts.setSpeechRate(Platform.isIOS ? 0.52 : 0.5);
      await _tts.setPitch(1.0);
      await _tts.awaitSpeakCompletion(true); // để biết khi nào đọc xong

      final voices = ((await _tts.getVoices) as List? ?? [])
          .whereType<Map<Object?, Object?>>()
          .where(
            (v) => '${v['locale']}'
                .toLowerCase()
                .replaceAll('_', '-')
                .startsWith('vi'),
          )
          .toList();
      if (voices.isEmpty) return; // máy chưa có giọng Việt → để engine tự xử
      int score(Map<Object?, Object?> v) {
        final q = '${v['quality']}'.toLowerCase();
        final name = '${v['name']}'.toLowerCase();
        var s = switch (q) {
          'very high' || '500' => 50,
          'high' || '400' => 40,
          'normal' || '300' => 30,
          _ => 20,
        };
        // Giọng "enhanced/premium" của iOS hay hơn hẳn giọng mặc định.
        if (name.contains('enhanced') || name.contains('premium')) s += 20;
        // Giọng cần mạng đọc hay nhưng chậm/mất khi sóng yếu → ưu tiên giọng có sẵn.
        if ('${v['network_required']}' == '1' ||
            '${v['network_required']}' == 'true') {
          s -= 5;
        }
        return s;
      }

      voices.sort((a, b) => score(b) - score(a));
      final best = voices.first;
      await _tts.setVoice({
        'name': '${best['name']}',
        'locale': '${best['locale']}',
      });
    } catch (_) {
      // Không chọn được giọng thì vẫn đọc bằng mặc định, không làm hỏng dẫn đường.
    }
  }

  static const _googleTts = 'com.google.android.tts';

  /// Thêm câu vào hàng đợi. [step] = câu thuộc chỗ rẽ nào: tới lượt mà xe đã qua chỗ
  /// rẽ đó thì bỏ (không đọc câu lỗi thời). [urgent] = xoá hàng đợi, cắt câu đang
  /// đọc (chỉ dùng cho "Bạn đã đến nơi").
  void _say(String text, {int? step, bool urgent = false}) {
    if (urgent) {
      _voiceQueue.clear();
      _tts.stop();
    }
    _voiceQueue.add((text: text, step: step));
    // Dồn quá nhiều thì bỏ câu cũ nhất — câu mới luôn đúng thời điểm hơn.
    while (_voiceQueue.length > 2) {
      _voiceQueue.removeAt(0);
    }
    _pumpVoice();
  }

  Future<void> _pumpVoice() async {
    if (_speaking) return;
    _speaking = true;
    try {
      while (_voiceQueue.isNotEmpty) {
        final u = _voiceQueue.removeAt(0);
        final stale =
            u.step != null &&
            (state.mode != NavMode.navigating || u.step != state.stepIndex);
        if (stale) continue;
        // Chặn trường hợp engine không báo "đọc xong" → hàng đợi kẹt mãi.
        await _tts
            .speak(_normalize(u.text))
            .timeout(const Duration(seconds: 12), onTimeout: () => null);
      }
    } catch (_) {
      // Lỗi engine đọc không được làm hỏng dẫn đường.
    } finally {
      _speaking = false;
    }
  }

  /// "1.2 km" / "300 m" → đọc thành chữ cho engine tiếng Việt.
  static String _normalize(String text) => text
      .replaceAllMapped(
        RegExp(r'(\d) km(?=[\s,.]|$)'),
        (m) => '${m[1]} ki lô mét',
      )
      .replaceAllMapped(RegExp(r'(\d) m(?=[\s,.]|$)'), (m) => '${m[1]} mét');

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
    var left = _simSpeedMps * state.simSpeed * _tick.inMilliseconds / 1000;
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
