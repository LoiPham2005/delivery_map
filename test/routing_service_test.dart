import 'package:delivery_map/features/delivery/services/mock_orders.dart';
import 'package:delivery_map/features/delivery/services/routing_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Máy chủ không tồn tại → buộc dùng thuật toán offline.
  final service = RoutingService(
    Dio(BaseOptions(baseUrl: 'http://127.0.0.1:9')),
  );

  test('offline fallback visits every order exactly once', () async {
    final orders = mockOrders();
    final plan = await service.optimize(mockDepot.location, [
      for (final o in orders) (id: o.id, location: o.location),
    ]);

    expect(plan.fromRoadNetwork, isFalse);
    expect(plan.orderIds.toSet(), orders.map((o) => o.id).toSet());
    expect(plan.orderIds.length, orders.length);
    // Khép vòng: kho → mọi điểm → kho.
    expect(plan.legs.length, orders.length + 1);
    expect(plan.geometry.first, mockDepot.location);
    expect(plan.geometry.last, mockDepot.location);
  });

  test('optimized route is shorter than creation order', () async {
    final orders = mockOrders();
    final plan = await service.optimize(mockDepot.location, [
      for (final o in orders) (id: o.id, location: o.location),
    ]);

    expect(plan.distanceM, lessThan(plan.unoptimizedDistanceM!));
    expect(plan.savingPercent, greaterThan(20));
  });
}
