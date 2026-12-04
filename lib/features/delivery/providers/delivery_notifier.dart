import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/geo.dart';
import '../models/order.dart';
import '../models/route_plan.dart';
import '../services/mock_orders.dart';
import '../services/delivery_store.dart';
import '../services/routing_service.dart';

part 'delivery_notifier.g.dart';

enum TripPhase { planning, running, finished }

/// Thời gian dừng giao mỗi điểm (đỗ xe, gọi khách, ký nhận) — cộng vào ETA.
const serviceTimePerStop = Duration(minutes: 4);

class DeliveryState {
  const DeliveryState({
    required this.depot,
    required this.orders,
    this.plan,
    this.phase = TripPhase.planning,
    this.optimizing = false,
    this.startedAt,
    this.finishedAt,
    this.planFrom,
  });

  final Depot depot;

  /// Đơn theo thứ tự gốc (thứ tự tạo đơn).
  final List<Order> orders;
  final RoutePlan? plan;
  final TripPhase phase;
  final bool optimizing;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  /// Lúc tuyến hiện tại được (tối ưu lại) tính — giờ dự kiến tính từ mốc này.
  final DateTime? planFrom;

  /// Đơn theo thứ tự ghé (đã tối ưu thì theo tuyến, chưa thì theo thứ tự gốc).
  List<Order> get stops {
    final p = plan;
    if (p == null) return orders;
    final byId = {for (final o in orders) o.id: o};
    return p.orderIds.map((id) => byId[id]!).toList();
  }

  /// Điểm xuất phát mặc định khi chưa có GPS.
  LatLng get origin => depot.location;

  Order? get nextStop {
    for (final o in stops) {
      if (o.isPending) return o;
    }
    return null;
  }

  int get deliveredCount =>
      orders.where((o) => o.status == OrderStatus.delivered).length;
  int get failedCount =>
      orders.where((o) => o.status == OrderStatus.failed).length;
  int get pendingCount => orders.where((o) => o.isPending).length;

  int get codCollected => orders
      .where((o) => o.status == OrderStatus.delivered)
      .fold(0, (s, o) => s + o.codAmount);
  int get codTotal => orders.fold(0, (s, o) => s + o.codAmount);

  /// Giờ dự kiến tới từng điểm (theo thứ tự [stops]), tính từ giờ xuất phát.
  List<DateTime> get etas {
    final p = plan;
    if (p == null) return const [];
    var t = planFrom ?? startedAt ?? DateTime.now();
    final s = stops;
    final result = <DateTime>[];
    for (var i = 0; i < p.orderIds.length && i < s.length; i++) {
      // Đơn đã xong: giờ thật lúc xác nhận; chặng của nó không tính nữa.
      if (!s[i].isPending) {
        result.add(s[i].proof?.at ?? t);
        continue;
      }
      t = t.add(Duration(seconds: p.legs[i].durationS.round()));
      result.add(t);
      t = t.add(serviceTimePerStop);
    }
    return result;
  }

  DeliveryState copyWith({
    List<Order>? orders,
    RoutePlan? plan,
    TripPhase? phase,
    bool? optimizing,
    DateTime? startedAt,
    DateTime? finishedAt,
    DateTime? planFrom,
  }) => DeliveryState(
    depot: depot,
    orders: orders ?? this.orders,
    plan: plan ?? this.plan,
    phase: phase ?? this.phase,
    optimizing: optimizing ?? this.optimizing,
    startedAt: startedAt ?? this.startedAt,
    finishedAt: finishedAt ?? this.finishedAt,
    planFrom: planFrom ?? this.planFrom,
  );
}

@Riverpod(keepAlive: true)
class DeliveryNotifier extends _$DeliveryNotifier {
  bool _relocated = false;

  /// Vị trí thật lần gần nhất dùng để sắp "gần nhất trước". Tuyến tối ưu từ máy chủ
  /// về muộn (mở app) thì vẫn sắp lại theo vị trí này, không để kết quả cũ đè lên.
  LatLng? _anchor;

  @override
  DeliveryState build() {
    _relocated = false;
    final s = DeliveryState(depot: mockDepot, orders: mockOrders());
    // Tự xếp tuyến ngay khi mở app — tài xế không phải bấm gì.
    Future.microtask(optimize);
    // Nạp lại kết quả giao đã lưu trên máy (tắt app mở lại vẫn còn).
    Future.microtask(_restore);
    return s;
  }

  Future<void> _restore() async {
    try {
      final saved = await ref.read(deliveryStoreProvider).loadAll();
      if (saved.isEmpty) return;
      final orders = [
        for (final o in state.orders)
          if (saved[o.id] case final r?)
            o.copyWith(status: r.status, proof: r.proof)
          else
            o,
      ];
      final done = orders.every((o) => !o.isPending);
      final first = saved.values
          .map((r) => r.proof.at)
          .reduce((a, b) => a.isBefore(b) ? a : b);
      state = state.copyWith(
        orders: orders,
        phase: done ? TripPhase.finished : TripPhase.running,
        startedAt: first,
      );
      final anchor = _anchor;
      if (anchor != null) reorderFrom(anchor);
    } catch (_) {
      // Đọc lỗi → chạy như mới, không chặn app.
    }
  }

  /// Dữ liệu demo nằm ở Hà Nội. Nếu tài xế đang ở xa (vd TP.HCM), dời cả kho + đơn
  /// về quanh chỗ tài xế đứng để demo được ở bất cứ đâu.
  Future<void> placeAround(LatLng me) async {
    // Mỗi lần mở app dời một lần (kể cả khi đã nạp lại đơn đã giao từ máy).
    if (_relocated) return;
    _relocated = true;
    final shift = metersBetween(me, state.depot.location);
    if (shift < 30000) return;
    // Kho đặt lệch ~400 m về phía tây nam, không trùng đúng chỗ người dùng — trùng thì
    // ô kho đen nằm ngay dưới chấm xanh, trông như chấm xanh có khung đen.
    final dLat = me.latitude - 0.003 - state.depot.location.latitude;
    final dLng = me.longitude - 0.003 - state.depot.location.longitude;
    LatLng move(LatLng p) => LatLng(p.latitude + dLat, p.longitude + dLng);
    state = DeliveryState(
      depot: Depot(name: 'Kho gần bạn', location: move(state.depot.location)),
      orders: [for (final o in state.orders) o.moveTo(move(o.location))],
    );
    await optimize();
    await _fixAddresses();
  }

  /// Địa chỉ demo là phố Hà Nội — dời đi rồi thì hỏi OSM tên đường thật ở chỗ mới.
  /// Nominatim giới hạn 1 request/giây nên gọi lần lượt.
  Future<void> _fixAddresses() async {
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://nominatim.openstreetmap.org',
        headers: {'User-Agent': 'GoRoute-demo/1.0'},
        connectTimeout: const Duration(seconds: 6),
      ),
    );
    for (final o in List.of(state.orders)) {
      try {
        final res = await dio.get<Map<String, dynamic>>(
          '/reverse',
          queryParameters: {
            'format': 'jsonv2',
            'lat': o.location.latitude,
            'lon': o.location.longitude,
            'zoom': 17,
            'accept-language': 'vi',
          },
        );
        final a = (res.data?['address'] as Map?) ?? const {};
        final parts = [
          a['house_number'],
          a['road'],
          a['suburb'] ?? a['quarter'] ?? a['city_district'],
        ].whereType<String>().toList();
        if (parts.isNotEmpty) {
          final num = RegExp(r'^\d+').stringMatch(o.address) ?? '';
          final text = a['house_number'] == null && num.isNotEmpty
              ? '$num ${parts.join(', ')}'
              : parts.join(', ');
          state = state.copyWith(
            orders: [
              for (final x in state.orders)
                x.id == o.id ? x.withAddress(text) : x,
            ],
          );
        }
      } on DioException {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 1100));
    }
  }

  Future<void> optimize() async {
    if (state.optimizing) return;
    state = state.copyWith(optimizing: true);
    try {
      final plan = await ref.read(routingServiceProvider).optimize(
        state.depot.location,
        [for (final o in state.orders) (id: o.id, location: o.location)],
      );
      state = state.copyWith(plan: plan, optimizing: false);
      final anchor = _anchor;
      if (anchor != null) reorderFrom(anchor);
    } catch (_) {
      state = state.copyWith(optimizing: false);
    }
  }

  /// Sắp lại các đơn CÒN LẠI theo kiểu "gần nhất trước", tính từ vị trí GPS THẬT
  /// [here] của tài xế: đơn kế tiếp (ghim cam) = đơn gần mình nhất, sau đó từ đơn đó
  /// lại chọn đơn gần nhất… Gọi lúc có vị trí lần đầu và mỗi lần giao xong một đơn.
  ///
  /// Dễ hiểu cho tài xế: ghim cam luôn là đơn gần chỗ mình đang đứng nhất. Đơn đã
  /// xong giữ ở đầu danh sách theo thứ tự đã làm.
  void reorderFrom(LatLng? here) {
    if (here == null) return;
    _anchor = here;
    final pending = [
      for (final o in state.stops)
        if (o.isPending) o,
    ];
    if (pending.isEmpty) return;
    final done = [
      for (final o in state.stops)
        if (!o.isPending) o,
    ]..sort((a, b) => a.proof!.at.compareTo(b.proof!.at));

    final ordered = <Order>[];
    final legs = <RouteLeg>[];
    var cur = here;
    final left = [...pending];
    while (left.isNotEmpty) {
      left.sort(
        (a, b) => metersBetween(
          cur,
          a.location,
        ).compareTo(metersBetween(cur, b.location)),
      );
      final next = left.removeAt(0);
      // Đường chim bay × 1,3 ≈ đường thật — đủ để ước giờ tới trong danh sách.
      final d = metersBetween(cur, next.location) * 1.3;
      legs.add(RouteLeg(distanceM: d, durationS: d / _cityMps));
      ordered.add(next);
      cur = next.location;
    }

    state = state.copyWith(
      planFrom: DateTime.now(),
      plan: RoutePlan(
        orderIds: [for (final o in done) o.id, for (final o in ordered) o.id],
        geometry: const [],
        legs: [
          for (final _ in done) const RouteLeg(distanceM: 0, durationS: 0),
          ...legs,
        ],
        stopGeometryIndex: const [],
        fromRoadNetwork: false,
        unoptimizedDistanceM: state.plan?.unoptimizedDistanceM,
      ),
    );
  }

  /// Tốc độ trung bình trong phố (~25 km/h) để ước giờ tới.
  static const _cityMps = 25 / 3.6;

  /// Lần đầu bấm "Bắt đầu" trong ngày.
  void markStarted() {
    if (state.startedAt != null) return;
    state = state.copyWith(phase: TripPhase.running, startedAt: DateTime.now());
  }

  void confirmDelivered(
    String orderId, {
    required String? photoPath,
    Uint8List? signature,
    LatLng? at,
  }) => _update(
    orderId,
    OrderStatus.delivered,
    DeliveryProof(
      at: DateTime.now(),
      photoPath: photoPath,
      signature: signature,
      location: at,
    ),
  );

  void markFailed(String orderId, FailReason reason, {LatLng? at}) => _update(
    orderId,
    OrderStatus.failed,
    DeliveryProof(at: DateTime.now(), failReason: reason, location: at),
  );

  void reset() {
    ref.read(deliveryStoreProvider).clear();
    state = build();
  }

  void _update(String id, OrderStatus status, DeliveryProof proof) {
    final orders = [
      for (final o in state.orders)
        o.id == id ? o.copyWith(status: status, proof: proof) : o,
    ];
    final done = orders.every((o) => !o.isPending);
    state = state.copyWith(
      orders: orders,
      phase: done ? TripPhase.finished : null,
      finishedAt: done ? DateTime.now() : null,
    );
    _persist(id, status, proof);
  }

  /// Lưu xuống máy; ảnh được chép vào thư mục riêng của app rồi mới lưu đường dẫn.
  Future<void> _persist(
    String id,
    OrderStatus status,
    DeliveryProof proof,
  ) async {
    final store = ref.read(deliveryStoreProvider);
    try {
      final kept = await store.keepPhoto(proof.photoPath, id);
      final p = kept == proof.photoPath
          ? proof
          : DeliveryProof(
              at: proof.at,
              photoPath: kept,
              signature: proof.signature,
              failReason: proof.failReason,
              location: proof.location,
            );
      await store.save(id, status, p);
      if (kept != proof.photoPath) {
        state = state.copyWith(
          orders: [
            for (final o in state.orders) o.id == id ? o.copyWith(proof: p) : o,
          ],
        );
      }
    } catch (_) {
      // Lưu lỗi không làm hỏng việc giao trong phiên hiện tại.
    }
  }
}
