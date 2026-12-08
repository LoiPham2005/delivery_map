import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../core/camera_animator.dart';
import '../../core/location.dart';
import '../../core/map_style.dart';
import '../../design/app_theme.dart';
import 'confirm_delivery_page.dart';
import '../../core/traffic.dart';
import 'models/order.dart';
import 'models/place.dart';
import 'providers/saved_places_notifier.dart';
import 'services/place_service.dart';
import 'order_search_page.dart';
import 'providers/delivery_notifier.dart';
import 'providers/navigation_notifier.dart';
import 'summary_page.dart';
import 'widgets/bottom_cards.dart';
import 'services/route_traffic.dart';
import 'widgets/driver_layer.dart';
import 'widgets/map_markers.dart';
import 'widgets/map_overlays.dart';

/// Zoom khi dẫn đường.
const _navZoom = 17.5;

/// Màn chính — một bản đồ, một thẻ dưới đáy, như Google Maps.
///
/// Hiệu năng: màn này chỉ vẽ lại khi trạng thái đổi (chọn đơn, bắt đầu, tới nơi…).
/// Xe chạy + camera bám theo được cập nhật từng khung hình qua [PoseInterpolator]
/// và [DriverLayer] — không kéo cả màn vẽ lại 10 lần/giây.
class DeliveryMapPage extends HookConsumerWidget {
  const DeliveryMapPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final map = useMemoized(MapController.new);
    final animCtrl = useAnimationController();
    final camera = useMemoized(() => CameraAnimator(map, animCtrl), [animCtrl]);
    final interp = useMemoized(PoseInterpolator.new);
    final mapReady = useRef(false);
    final following = useState(false);
    // La bàn: true = Bắc luôn ở trên; false = bản đồ xoay theo hướng xe chạy.
    final northUp = useState(false);

    // Chỉ theo dõi những gì làm đổi bố cục — không theo dõi vị trí xe.
    final d = ref.watch(deliveryProvider);
    final mode = ref.watch(navigationProvider.select((n) => n.mode));
    final orderId = ref.watch(navigationProvider.select((n) => n.orderId));
    final route = ref.watch(navigationProvider.select((n) => n.route));
    final place = ref.watch(navigationProvider.select((n) => n.place));
    final savedPlaces = ref.watch(savedPlacesProvider);
    final simulating = ref.watch(
      navigationProvider.select((n) => n.simulating),
    );
    final hasLocation = ref.watch(
      myLocationProvider.select((l) => l.position != null),
    );
    final accuracy = ref.watch(
      myLocationProvider.select((l) => (l.accuracyM / 10).round() * 10.0),
    );
    final style = ref.watch(mapStyleProvider);
    final traffic = ref.watch(trafficProvider);
    // Lớp giao thông tự tải lại 2 phút một lần cho số liệu mới.
    final trafficReset = useMemoized(
      () =>
          Stream<void>.periodic(const Duration(minutes: 2)).asBroadcastStream(),
    );
    final navigating = mode == NavMode.navigating;
    final followingNow = following.value && navigating;

    final padding = MediaQuery.paddingOf(context);
    final screen = MediaQuery.sizeOf(context);

    // Khung nhìn chừa chỗ cho thanh trên + thẻ dưới.
    EdgeInsets fitPadding() =>
        EdgeInsets.fromLTRB(48, padding.top + 140, 88, screen.height * 0.42);

    void fit(List<LatLng> pts) {
      if (!mapReady.value || pts.isEmpty) return;
      camera.fitBounds(pts, fitPadding());
    }

    void fitAll() {
      final s = ref.read(deliveryProvider);
      fit([
        ?ref.read(myLocationProvider).position,
        s.depot.location,
        ...s.orders.map((o) => o.location),
      ]);
    }

    // ---- Vòng lặp từng khung hình: trượt xe + camera bám theo. ----
    final followRef = useRef(false);
    followRef.value = followingNow;
    final northUpRef = useRef(false);
    // Mức zoom khi bám theo xe — nút +/− đổi được, vòng lặp bám xe trượt dần tới mức này.
    final followZoom = useRef(_navZoom);
    northUpRef.value = northUp.value;
    final vsync = useSingleTickerProvider();
    useEffect(() {
      final ticker = vsync.createTicker((elapsed) {
        interp.tick(elapsed);
        final p = interp.pose.value;
        if (p != null && followRef.value && mapReady.value) {
          final north = northUpRef.value;
          // Xoay dần về góc đích (đổi chế độ la bàn không bị giật một phát).
          final cur = map.camera.rotation;
          var diff = ((north ? 0.0 : -p.heading) - cur) % 360;
          if (diff > 180) diff -= 360;
          final rot = diff.abs() < 0.05 ? cur + diff : cur + diff * 0.18;
          final z = map.camera.zoom;
          final dz = followZoom.value - z;
          map.moveAndRotate(
            north ? p.position : _ahead(p.position, p.heading),
            dz.abs() < 0.01 ? followZoom.value : z + dz * 0.18,
            rot,
          );
        }
      })..start();
      return ticker.dispose;
    }, const []);

    // Nguồn vị trí: GPS thật (~1 lần/giây) hoặc xe giả lập (10 lần/giây).
    final lastGps = useRef<LatLng?>(null);
    ref.listen(myLocationProvider, (_, l) {
      if (ref.read(navigationProvider).simulating || l.position == null) return;
      final p = l.position!;
      // GPS không báo hướng khi đi chậm → tự tính từ 2 điểm liên tiếp.
      var h = l.heading;
      final prev = lastGps.value;
      if (h == 0 && prev != null && prev != p) {
        h = const Distance().bearing(prev, p);
      }
      lastGps.value = p;
      interp.setTarget(p, h);
    });
    ref.listen(
      navigationProvider.select((n) => (n.simPosition, n.simHeading)),
      (_, s) {
        final (pos, h) = s;
        if (pos != null) interp.setTarget(pos, h);
      },
    );
    // Tắt giả lập → quay về chấm GPS thật.
    ref.listen(navigationProvider.select((n) => n.simulating), (prev, sim) {
      if (prev == true && !sim) {
        final p = ref.read(myLocationProvider).position;
        if (p != null) interp.setTarget(p, 0, snap: true);
      }
    });

    // Mở app: xin quyền vị trí như Google Maps.
    useEffect(() {
      Future.microtask(ref.read(myLocationProvider.notifier).start);
      return null;
    }, const []);

    // Quay lại app (vd vừa bật quyền trong Cài đặt) → tự kiểm tra lại, hiện chấm xanh ngay.
    useOnAppLifecycleStateChange((_, s) {
      if (s == AppLifecycleState.resumed) {
        ref.read(myLocationProvider.notifier).recheck();
      }
    });

    // Có vị trí lần đầu: đưa dữ liệu demo về gần, rồi khung bản đồ vừa đủ.
    final hadPosition = useRef(false);
    ref.listen(myLocationProvider.select((l) => l.position), (_, pos) async {
      if (pos == null || hadPosition.value) return;
      hadPosition.value = true;
      interp.setTarget(pos, 0, snap: true);
      await ref.read(deliveryProvider.notifier).placeAround(pos);
      // Ghim cam đầu tiên = đơn gần chỗ mình đang đứng nhất.
      ref.read(deliveryProvider.notifier).reorderFrom(pos);
      fitAll();
    });

    // Xem trước → khung vừa đường. Bắt đầu → bay vào góc nhìn lái xe rồi bám theo.
    ref.listen(navigationProvider.select((n) => (n.mode, n.route)), (
      prev,
      next,
    ) {
      final (m, r) = next;
      if (m == NavMode.preview && r != null) {
        following.value = false;
        fit(r.geometry);
      } else if (m == NavMode.navigating && prev?.$1 != NavMode.navigating) {
        HapticFeedback.mediumImpact();
        final p = interp.pose.value;
        if (p == null) {
          following.value = true;
          return;
        }
        camera.flyTo(
          _ahead(p.position, p.heading),
          _navZoom,
          rotation: -p.heading,
          duration: const Duration(milliseconds: 900),
        );
        Future.delayed(const Duration(milliseconds: 900), () {
          if (ref.read(navigationProvider).mode == NavMode.navigating) {
            following.value = true;
          }
        });
      } else if (m == NavMode.arrived) {
        HapticFeedback.heavyImpact();
        following.value = false;
        // Khung vừa đủ thấy xe + điểm giao.
        final p = interp.pose.value?.position;
        final id = ref.read(navigationProvider).orderId;
        final o = ref
            .read(deliveryProvider)
            .orders
            .where((e) => e.id == id)
            .firstOrNull;
        final dest =
            o?.location ?? ref.read(navigationProvider).place?.location;
        if (p != null && dest != null) {
          camera.fitBounds([p, dest], fitPadding(), maxZoom: 18);
        } else {
          camera.flyTo(map.camera.center, _navZoom);
        }
      } else if (m == NavMode.idle && prev?.$1 != NavMode.idle) {
        following.value = false;
        camera.flyTo(map.camera.center, map.camera.zoom.clamp(12, 16));
      }
    });

    // Hết đơn → báo cáo.
    ref.listen(deliveryProvider.select((s) => s.phase), (prev, phase) {
      if (phase == TripPhase.finished && prev != phase) {
        ref.read(navigationProvider.notifier).close();
        Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const SummaryPage()));
      }
    });

    void select(Order o) {
      HapticFeedback.selectionClick();
      ref.read(navigationProvider.notifier).preview(o.id);
    }

    Future<void> deliver(Order o) async {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ConfirmDeliveryPage(orderId: o.id),
        ),
      );
      // Giao xong → chọn đơn còn lại gần chỗ mình đang đứng nhất, chọn sẵn để chỉ cần
      // bấm "Bắt đầu".
      final updated = ref
          .read(deliveryProvider)
          .orders
          .firstWhere((x) => x.id == o.id);
      if (!updated.isPending) {
        // Lấy vị trí GPS THẬT (không phải xe chạy thử) → đơn kế = đơn gần mình nhất.
        ref
            .read(deliveryProvider.notifier)
            .reorderFrom(ref.read(myLocationProvider).position);
        final next = ref.read(deliveryProvider).nextStop;
        if (next != null) {
          select(next);
        } else {
          ref.read(navigationProvider.notifier).close();
        }
      }
    }

    void goToPlace(Place p) {
      HapticFeedback.selectionClick();
      ref.read(navigationProvider.notifier).previewPlace(p);
    }

    /// Nhấn giữ bản đồ → thả ghim, tra địa chỉ, xem đường tới đó.
    Future<void> pickPoint(LatLng at) async {
      HapticFeedback.mediumImpact();
      final nav = ref.read(navigationProvider.notifier);
      final draft = Place(name: 'Điểm đã chọn', location: at);
      nav.previewPlace(draft);
      final found = await ref.read(placeServiceProvider).reverse(at);
      final current = ref.read(navigationProvider).place;
      if (found != null && current != null && !current.isSaved) {
        nav.updatePlace(
          current.copyWith(name: found.name, address: found.address),
        );
      }
    }

    Future<void> search() async {
      final picked = await Navigator.of(context).push<Object>(
        MaterialPageRoute(builder: (_) => const OrderSearchPage()),
      );
      switch (picked) {
        case Order o:
          select(o);
        case Place p:
          goToPlace(p);
      }
    }

    void report() => Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const SummaryPage()));

    final stops = d.stops;
    final next = d.nextStop;

    // Mất đơn đang chọn (vd vừa bấm ✕) → quay về thẻ mặc định.
    final shownMode = orderId == null && place == null ? NavMode.idle : mode;
    final bottom = switch (shownMode) {
      NavMode.idle => NextStopCard(
        onGo: select,
        onShowList: () => showStopList(context, onPick: select),
        onShowSummary: report,
      ),
      NavMode.preview when orderId != null => PlaceCard(
        orderId: orderId,
        onDeliver: deliver,
      ),
      NavMode.preview => DestinationCard(
        place: place!,
        onSave: (p) => showSavePlaceSheet(context, p),
      ),
      NavMode.navigating => const NavBottomBar(),
      NavMode.arrived when orderId != null => ArrivedCard(
        orderId: orderId,
        onDeliver: deliver,
      ),
      NavMode.arrived => DestinationArrivedCard(place: place!),
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: style.isDark && !navigating
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: Stack(
          children: [
            FlutterMap(
              mapController: map,
              options: MapOptions(
                initialCenter: d.depot.location,
                initialZoom: 13,
                backgroundColor: style.isDark
                    ? const Color(0xFF1F2937)
                    : AppColors.bg,
                // Cho xoay bằng 2 ngón như Google Maps (la bàn hiện ra để xoay về Bắc).
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all,
                ),
                onMapReady: () {
                  mapReady.value = true;
                  fitAll();
                },
                onLongPress: (_, at) {
                  if (!navigating) pickPoint(at);
                },
                onTap: (_, _) {
                  if (mode == NavMode.preview) {
                    ref.read(navigationProvider.notifier).close();
                  }
                },
                onPositionChanged: (_, hasGesture) {
                  if (!hasGesture) return;
                  camera.stop();
                  if (following.value) following.value = false;
                },
              ),
              children: [
                _tiles(
                  context,
                  style.url,
                  traffic ? style.trafficFilter : style.filter,
                ),
                if (style.labelsUrl != null)
                  _tiles(context, style.labelsUrl!, null),
                if (traffic)
                  TileLayer(
                    urlTemplate: trafficTileUrl(dark: style.isDark),
                    userAgentPackageName: 'com.goroute.delivery',
                    maxNativeZoom: 18,
                    retinaMode: RetinaMode.isHighDensity(context),
                    reset: trafficReset,
                    tileUpdateTransformer: TileUpdateTransformers.throttle(
                      const Duration(milliseconds: 150),
                    ),
                    tileDisplay: const TileDisplay.instantaneous(),
                  ),
                // Tới nơi thì bỏ đường xanh (như Google Maps) — chỉ còn xe + điểm giao.
                if (route != null &&
                    (mode == NavMode.preview || mode == NavMode.navigating))
                  RouteLayer(
                    geometry: route.geometry,
                    pose: interp.pose,
                    trim: navigating,
                    jams: [
                      for (final j
                          in ref.watch(routeTrafficProvider(route)).value ??
                              const <TrafficSpan>[])
                        (start: j.start, end: j.end, color: j.color),
                    ],
                  ),
                MarkerLayer(
                  rotate: true,
                  markers: [
                    Marker(
                      point: d.depot.location,
                      width: 32,
                      height: 32,
                      child: const DepotPin(),
                    ),
                    for (var i = 0; i < stops.length; i++)
                      if (!navigating || stops[i].id == orderId)
                        Marker(
                          point: stops[i].location,
                          width: pinSize.width,
                          height: pinSize.height,
                          alignment: Alignment.topCenter,
                          child: GestureDetector(
                            onTap: () => select(stops[i]),
                            child: OrderPin(
                              order: stops[i],
                              label: '${i + 1}',
                              selected: stops[i].id == orderId,
                              next: stops[i].id == next?.id,
                            ),
                          ),
                        ),
                  ],
                ),
                // Địa điểm đã lưu (biểu tượng người dùng chọn) + ghim đỏ điểm vừa chọn.
                MarkerLayer(
                  rotate: true,
                  markers: [
                    for (final sp in savedPlaces)
                      if (!navigating || sp.location == place?.location)
                        Marker(
                          point: sp.location,
                          width: 34,
                          height: 34,
                          child: GestureDetector(
                            onTap: () => goToPlace(sp),
                            child: SavedPlacePin(
                              icon: sp.icon?.icon ?? Icons.star_rounded,
                              color: sp.icon?.color ?? Colors.amber,
                              selected: sp.location == place?.location,
                            ),
                          ),
                        ),
                    if (place != null &&
                        mode != NavMode.idle &&
                        !savedPlaces.any((e) => e.location == place.location))
                      Marker(
                        point: place.location,
                        width: pinSize.width,
                        height: pinSize.height,
                        alignment: Alignment.topCenter,
                        child: const DroppedPin(),
                      ),
                  ],
                ),
                DriverLayer(
                  pose: interp.pose,
                  navigating: navigating,
                  accuracyM: simulating ? 0 : accuracy,
                ),
              ],
            ),

            // Trên cùng: thanh tìm kiếm, hoặc băng chỉ dẫn rẽ khi đang đi.
            Positioned(
              left: 12,
              right: 12,
              top: padding.top + 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (navigating)
                    const NavBanner()
                  else
                    TopSearchBar(onSearch: search, onReport: report),
                  const SizedBox(height: 10),
                  const OfflineBanner(),
                  const LocationPrompt(),
                ],
              ),
            ),

            // Nút bản đồ: giữa mép phải theo chiều dọc — không vướng thanh tìm kiếm
            // lẫn thẻ dưới. Align không nhận chạm ở chỗ trống → vẫn kéo bản đồ được.
            Positioned(
              right: 12,
              top: 0,
              bottom: 0,
              // Hơi cao hơn giữa màn (y = -0.35) — đủ thấp để không lẹm băng chỉ dẫn.
              child: Align(
                alignment: const Alignment(0, -0.35),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Như Google Maps: chạm lần 1 → Bắc lên trên, chạm lần nữa → xoay
                    // theo hướng xe. Khi dẫn đường thì la bàn luôn hiện.
                    CompassButton(
                      map: map,
                      alwaysVisible: navigating || northUp.value,
                      onTap: () {
                        final r = map.camera.rotation % 360;
                        final isNorth = r < 1 || r > 359;
                        final p = interp.pose.value;
                        if (!isNorth) {
                          northUp.value = true;
                          if (!navigating) {
                            camera.flyTo(
                              map.camera.center,
                              map.camera.zoom,
                              duration: const Duration(milliseconds: 400),
                            );
                          }
                        } else {
                          northUp.value = false;
                          if (!navigating && p != null) {
                            camera.flyTo(
                              p.position,
                              math.max(map.camera.zoom, 16),
                              rotation: -p.heading,
                              duration: const Duration(milliseconds: 500),
                            );
                          }
                        }
                        if (navigating) following.value = true;
                      },
                    ),
                    const SizedBox(height: 10),
                    MapRoundButton(
                      icon: Icons.layers_rounded,
                      tooltip: 'Loại bản đồ',
                      onTap: () => showMapStyleSheet(context),
                    ),
                    const SizedBox(height: 10),
                    MapRoundButton(
                      icon: navigating && !followingNow
                          ? Icons.navigation_rounded
                          : Icons.my_location_rounded,
                      tooltip: 'Vị trí của tôi',
                      active: hasLocation || simulating,
                      onTap: () {
                        final p = interp.pose.value;
                        if (navigating) {
                          following.value = true;
                        } else if (p != null) {
                          camera.flyTo(p.position, 16.5);
                        } else {
                          ref.read(myLocationProvider.notifier).start();
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    ZoomButtons(
                      onZoom: (delta) {
                        HapticFeedback.selectionClick();
                        if (followingNow) {
                          // Đang bám xe: đổi mức zoom bám theo (vòng lặp tự trượt tới).
                          followZoom.value = (followZoom.value + delta).clamp(
                            14.0,
                            19.0,
                          );
                          return;
                        }
                        final cam = map.camera;
                        camera.flyTo(
                          cam.center,
                          (cam.zoom + delta).clamp(3.0, 19.0),
                          rotation: cam.rotation,
                          duration: const Duration(milliseconds: 250),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),

            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Đang dẫn đường mà người dùng kéo bản đồ đi chỗ khác → hiện nút
                  // "Về giữa" như Google Maps để quay lại bám theo xe.
                  if (navigating && !followingNow)
                    Padding(
                      padding: const EdgeInsets.only(left: 12, bottom: 10),
                      child: FilledButton.icon(
                        onPressed: () => following.value = true,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 42),
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          backgroundColor: Colors.white,
                          foregroundColor: AppColors.brand,
                          elevation: 3,
                          shadowColor: Colors.black38,
                          shape: const StadiumBorder(),
                        ),
                        icon: const Icon(Icons.navigation_rounded, size: 18),
                        label: const Text('Về giữa'),
                      ),
                    ),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: KeyedSubtree(
                      key: ValueKey('$mode$orderId${place?.location}'),
                      child: bottom,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Dịch tâm camera lên trước xe một chút để thấy đường phía trước.
  static LatLng _ahead(LatLng p, double heading) =>
      const Distance().offset(p, 110, heading);

  static Widget _tiles(BuildContext context, String url, ColorFilter? filter) {
    final layer = TileLayer(
      urlTemplate: url,
      userAgentPackageName: 'com.goroute.delivery',
      maxNativeZoom: 19,
      // Ô bản đồ chỉ 256 px, điện thoại màn 3x phải phóng to gấp 3 → nhoè. Màn mật độ
      // cao thì tải ô ở mức zoom kế tiếp (chi tiết gấp 4) rồi thu lại → nét gần gấp đôi.
      retinaMode: RetinaMode.isHighDensity(context),
      // Phóng to/thu nhỏ là mỗi mức zoom phải tải + giải mã cả lố tile mới; buffer to
      // thì số tile phải xử lý cùng lúc nhân lên → giật. Giữ vừa đủ.
      keepBuffer: 2,
      panBuffer: 0,
      // Mặc định mỗi khung hình (60 lần/giây) lúc kéo/zoom đều tính lại cần ô nào, tạo
      // widget cho ô mới, dọn ô cũ → khung hình nặng, giật. Gom lại tối đa ~7 lần/giây:
      // bản đồ vẫn trượt/zoom theo tay 60 fps, chỉ việc nạp ô mới là thưa ra.
      tileUpdateTransformer: TileUpdateTransformers.throttle(
        const Duration(milliseconds: 150),
      ),
      // Mỗi ô hiện mờ dần = thêm 1 hiệu ứng chạy cho từng ô (lúc zoom có hàng chục ô
      // cùng lúc). Hiện thẳng cho nhẹ.
      tileDisplay: const TileDisplay.instantaneous(),
    );
    return filter == null
        ? layer
        : ColorFiltered(colorFilter: filter, child: layer);
  }
}
