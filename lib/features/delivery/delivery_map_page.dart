import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../core/format.dart';
import 'confirm_delivery_page.dart';
import 'models/order.dart';
import 'providers/delivery_notifier.dart';
import 'providers/tracking_notifier.dart';
import 'summary_page.dart';
import 'widgets/map_markers.dart';
import 'widgets/order_detail_sheet.dart';
import 'widgets/route_panel.dart';

class DeliveryMapPage extends HookConsumerWidget {
  const DeliveryMapPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final map = useMemoized(MapController.new);
    final following = useState(true);
    final d = ref.watch(deliveryProvider);
    final t = ref.watch(trackingProvider);
    final plan = d.plan;
    final stops = d.stops;
    final next = d.nextStop;

    void fitAll() {
      final pts = [d.depot.location, ...d.orders.map((o) => o.location)];
      map.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds.fromPoints(pts),
          padding: EdgeInsets.fromLTRB(
            40,
            MediaQuery.paddingOf(context).top + 40,
            40,
            MediaQuery.sizeOf(context).height * 0.38,
          ),
        ),
      );
    }

    // Lần đầu mở: khung bản đồ vừa đủ mọi điểm.
    useEffect(() {
      WidgetsBinding.instance.addPostFrameCallback((_) => fitAll());
      return null;
    }, const []);

    // Xe chạy → camera bám theo (trừ khi tài xế đang tự kéo bản đồ).
    ref.listen(trackingProvider.select((s) => s.position), (_, pos) {
      if (pos != null && following.value && d.phase == TripPhase.running) {
        map.move(pos, map.camera.zoom < 15 ? 15.5 : map.camera.zoom);
      }
    });

    // Vào vùng geofence → rung máy.
    ref.listen(trackingProvider.select((s) => s.arrivedOrderId), (prev, id) {
      if (id != null && id != prev) HapticFeedback.heavyImpact();
    });

    // Về kho → mở báo cáo.
    ref.listen(deliveryProvider.select((s) => s.phase), (prev, phase) {
      if (phase == TripPhase.finished && prev != phase && context.mounted) {
        Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const SummaryPage()));
      }
    });

    Future<void> optimize() async {
      try {
        await ref.read(deliveryProvider.notifier).optimize();
        fitAll();
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text('Không tính được tuyến: $e')));
        }
      }
    }

    Future<void> start(TrackingSource source) async {
      ref.read(deliveryProvider.notifier).start();
      following.value = true;
      await ref.read(trackingProvider.notifier).start(source);
    }

    void openConfirm(Order order) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ConfirmDeliveryPage(orderId: order.id),
      ),
    );

    void showOrder(Order order) {
      following.value = false;
      map.move(order.location, 16);
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => OrderDetailSheet(
          orderId: order.id,
          onDeliver: () {
            Navigator.of(context).pop();
            openConfirm(order);
          },
        ),
      );
    }

    // Đường đã đi (xám) và còn lại (xanh) — tách tại vị trí xe.
    final geo = plan?.geometry ?? const <LatLng>[];
    final split = d.phase == TripPhase.planning
        ? 0
        : t.progressIndex.clamp(0, geo.isEmpty ? 0 : geo.length - 1);
    final done = [
      ...geo.take(split + 1),
      if (t.position != null && split > 0) t.position!,
    ];
    final remaining = [
      if (t.position != null && split > 0) t.position!,
      ...geo.skip(split),
    ];
    final scheme = Theme.of(context).colorScheme;
    final arrived = t.arrivedOrderId == null
        ? null
        : d.orders.firstWhere((o) => o.id == t.arrivedOrderId);

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: map,
            options: MapOptions(
              initialCenter: d.depot.location,
              initialZoom: 13,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onPositionChanged: (_, hasGesture) {
                if (hasGesture) following.value = false;
              },
            ),
            children: [
              TileLayer(
                urlTemplate:
                    'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.loipd.delivery_map',
              ),
              if (geo.isNotEmpty)
                PolylineLayer(
                  polylines: [
                    if (done.length > 1)
                      Polyline(
                        points: done,
                        strokeWidth: 5,
                        color: Colors.grey.shade500,
                      ),
                    Polyline(
                      points: remaining,
                      strokeWidth: 5,
                      color: scheme.primary,
                      borderStrokeWidth: 2,
                      borderColor: Colors.white,
                    ),
                  ],
                ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: d.depot.location,
                    width: 34,
                    height: 34,
                    child: const DepotPin(),
                  ),
                  for (var i = 0; i < stops.length; i++)
                    Marker(
                      point: stops[i].location,
                      width: 40,
                      height: 40,
                      child: GestureDetector(
                        onTap: () => showOrder(stops[i]),
                        child: Center(
                          child: OrderPin(
                            order: stops[i],
                            label: plan == null ? '' : '${i + 1}',
                            isNext:
                                d.phase == TripPhase.running &&
                                stops[i].id == next?.id,
                          ),
                        ),
                      ),
                    ),
                  if (d.phase != TripPhase.planning && t.position != null)
                    Marker(
                      point: t.position!,
                      width: 42,
                      height: 42,
                      child: DriverPin(heading: t.heading),
                    ),
                ],
              ),
            ],
          ),

          // Thanh trên cùng.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Material(
                elevation: 3,
                borderRadius: BorderRadius.circular(14),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.local_shipping, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tuyến giao hôm nay',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              '${d.depot.name} · ${d.orders.length} đơn · '
                              'đã thu ${formatMoney(d.codCollected)}',
                              style: Theme.of(context).textTheme.bodySmall,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      if (d.phase != TripPhase.planning)
                        IconButton(
                          tooltip: 'Làm lại từ đầu',
                          onPressed: () {
                            ref.read(trackingProvider.notifier).stop();
                            ref.read(deliveryProvider.notifier).reset();
                            fitAll();
                          },
                          icon: const Icon(Icons.restart_alt),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Ghi nguồn bản đồ (bắt buộc theo giấy phép OSM).
          Positioned(
            left: 14,
            top: MediaQuery.paddingOf(context).top + 82,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                '© OpenStreetMap contributors · OSRM',
                style: TextStyle(fontSize: 10, color: Colors.black54),
              ),
            ),
          ),

          // Nút bản đồ bên phải.
          Positioned(
            right: 12,
            top: MediaQuery.paddingOf(context).top + 90,
            child: Column(
              children: [
                FloatingActionButton.small(
                  heroTag: 'fit',
                  tooltip: 'Xem toàn tuyến',
                  onPressed: () {
                    following.value = false;
                    fitAll();
                  },
                  child: const Icon(Icons.zoom_out_map),
                ),
                if (d.phase == TripPhase.running) ...[
                  const SizedBox(height: 8),
                  FloatingActionButton.small(
                    heroTag: 'follow',
                    tooltip: 'Bám theo xe',
                    backgroundColor: following.value ? scheme.primary : null,
                    foregroundColor: following.value ? Colors.white : null,
                    onPressed: () {
                      following.value = true;
                      if (t.position != null) map.move(t.position!, 16);
                    },
                    child: const Icon(Icons.my_location),
                  ),
                ],
              ],
            ),
          ),

          DraggableScrollableSheet(
            initialChildSize: 0.34,
            minChildSize: 0.16,
            maxChildSize: 0.85,
            snap: true,
            builder: (context, scroll) => Material(
              elevation: 8,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              clipBehavior: Clip.antiAlias,
              child: RoutePanel(
                scrollController: scroll,
                onOrderTap: showOrder,
                onOptimize: optimize,
                onStart: start,
                onShowSummary: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const SummaryPage()),
                ),
              ),
            ),
          ),

          // Thẻ "Đã tới nơi" — nổi trên cùng khi xe vào geofence.
          if (arrived != null && arrived.isPending)
            Positioned(
              left: 12,
              right: 12,
              top: MediaQuery.paddingOf(context).top + 84,
              child: _ArrivalCard(
                order: arrived,
                onConfirm: () => openConfirm(arrived),
              ),
            ),
        ],
      ),
    );
  }
}

class _ArrivalCard extends StatelessWidget {
  const _ArrivalCard({required this.order, required this.onConfirm});
  final Order order;
  final VoidCallback onConfirm;

  @override
  Widget build(BuildContext context) => Material(
    elevation: 6,
    color: const Color(0xFFF57C00),
    borderRadius: BorderRadius.circular(14),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      child: Row(
        children: [
          const Icon(Icons.place, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Đã tới: ${order.customerName}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  order.codAmount > 0
                      ? 'Thu ${formatMoney(order.codAmount)}'
                      : 'Đã thanh toán',
                  style: const TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFFE65100),
            ),
            onPressed: onConfirm,
            child: const Text('Giao hàng'),
          ),
        ],
      ),
    ),
  );
}
