import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../models/order.dart';
import '../models/route_plan.dart';
import '../services/mock_orders.dart';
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
  });

  final Depot depot;

  /// Đơn theo thứ tự gốc (thứ tự tạo đơn).
  final List<Order> orders;
  final RoutePlan? plan;
  final TripPhase phase;
  final bool optimizing;
  final DateTime? startedAt;
  final DateTime? finishedAt;

  /// Đơn theo thứ tự ghé (đã tối ưu thì theo tuyến, chưa thì theo thứ tự gốc).
  List<Order> get stops {
    final p = plan;
    if (p == null) return orders;
    final byId = {for (final o in orders) o.id: o};
    return p.orderIds.map((id) => byId[id]!).toList();
  }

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
    var t = startedAt ?? DateTime.now();
    final result = <DateTime>[];
    for (var i = 0; i < p.orderIds.length; i++) {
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
  }) => DeliveryState(
    depot: depot,
    orders: orders ?? this.orders,
    plan: plan ?? this.plan,
    phase: phase ?? this.phase,
    optimizing: optimizing ?? this.optimizing,
    startedAt: startedAt ?? this.startedAt,
    finishedAt: finishedAt ?? this.finishedAt,
  );
}

@Riverpod(keepAlive: true)
class DeliveryNotifier extends _$DeliveryNotifier {
  @override
  DeliveryState build() =>
      DeliveryState(depot: mockDepot, orders: mockOrders());

  Future<void> optimize() async {
    if (state.optimizing || state.phase != TripPhase.planning) return;
    state = state.copyWith(optimizing: true);
    try {
      final plan = await ref.read(routingServiceProvider).optimize(
        state.depot.location,
        [for (final o in state.orders) (id: o.id, location: o.location)],
      );
      state = state.copyWith(plan: plan, optimizing: false);
    } catch (_) {
      state = state.copyWith(optimizing: false);
      rethrow;
    }
  }

  void start() {
    if (state.plan == null) return;
    state = state.copyWith(phase: TripPhase.running, startedAt: DateTime.now());
  }

  void confirmDelivered(
    String orderId, {
    required String? photoPath,
    required Uint8List signature,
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

  /// Xe đã về kho.
  void finish() {
    if (state.phase != TripPhase.running) return;
    state = state.copyWith(
      phase: TripPhase.finished,
      finishedAt: DateTime.now(),
    );
  }

  void reset() => state = build();

  void _update(String id, OrderStatus status, DeliveryProof proof) {
    state = state.copyWith(
      orders: [
        for (final o in state.orders)
          o.id == id ? o.copyWith(status: status, proof: proof) : o,
      ],
    );
  }
}
