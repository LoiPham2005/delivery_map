// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'route_traffic.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Kẹt xe dọc tuyến đang đi, lấy từ TomTom Routing (`sectionType=traffic`).
///
/// Gửi chính hình tuyến OSRM làm `supportingPoints` để TomTom dựng lại đúng con
/// đường đó, rồi đối chiếu từng khúc kẹt về chỉ số điểm trên tuyến của app.
/// Tự làm mới 2 phút/lần. Không có key / mất mạng → không tô gì.

@ProviderFor(routeTraffic)
final routeTrafficProvider = RouteTrafficFamily._();

/// Kẹt xe dọc tuyến đang đi, lấy từ TomTom Routing (`sectionType=traffic`).
///
/// Gửi chính hình tuyến OSRM làm `supportingPoints` để TomTom dựng lại đúng con
/// đường đó, rồi đối chiếu từng khúc kẹt về chỉ số điểm trên tuyến của app.
/// Tự làm mới 2 phút/lần. Không có key / mất mạng → không tô gì.

final class RouteTrafficProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<TrafficSpan>>,
          List<TrafficSpan>,
          FutureOr<List<TrafficSpan>>
        >
    with
        $FutureModifier<List<TrafficSpan>>,
        $FutureProvider<List<TrafficSpan>> {
  /// Kẹt xe dọc tuyến đang đi, lấy từ TomTom Routing (`sectionType=traffic`).
  ///
  /// Gửi chính hình tuyến OSRM làm `supportingPoints` để TomTom dựng lại đúng con
  /// đường đó, rồi đối chiếu từng khúc kẹt về chỉ số điểm trên tuyến của app.
  /// Tự làm mới 2 phút/lần. Không có key / mất mạng → không tô gì.
  RouteTrafficProvider._({
    required RouteTrafficFamily super.from,
    required NavRoute super.argument,
  }) : super(
         retry: null,
         name: r'routeTrafficProvider',
         isAutoDispose: true,
         dependencies: null,
         $allTransitiveDependencies: null,
       );

  @override
  String debugGetCreateSourceHash() => _$routeTrafficHash();

  @override
  String toString() {
    return r'routeTrafficProvider'
        ''
        '($argument)';
  }

  @$internal
  @override
  $FutureProviderElement<List<TrafficSpan>> $createElement(
    $ProviderPointer pointer,
  ) => $FutureProviderElement(pointer);

  @override
  FutureOr<List<TrafficSpan>> create(Ref ref) {
    final argument = this.argument as NavRoute;
    return routeTraffic(ref, argument);
  }

  @override
  bool operator ==(Object other) {
    return other is RouteTrafficProvider && other.argument == argument;
  }

  @override
  int get hashCode {
    return argument.hashCode;
  }
}

String _$routeTrafficHash() => r'4f36ebe8ab052ac549c1e8271384ce7dca734e26';

/// Kẹt xe dọc tuyến đang đi, lấy từ TomTom Routing (`sectionType=traffic`).
///
/// Gửi chính hình tuyến OSRM làm `supportingPoints` để TomTom dựng lại đúng con
/// đường đó, rồi đối chiếu từng khúc kẹt về chỉ số điểm trên tuyến của app.
/// Tự làm mới 2 phút/lần. Không có key / mất mạng → không tô gì.

final class RouteTrafficFamily extends $Family
    with $FunctionalFamilyOverride<FutureOr<List<TrafficSpan>>, NavRoute> {
  RouteTrafficFamily._()
    : super(
        retry: null,
        name: r'routeTrafficProvider',
        dependencies: null,
        $allTransitiveDependencies: null,
        isAutoDispose: true,
      );

  /// Kẹt xe dọc tuyến đang đi, lấy từ TomTom Routing (`sectionType=traffic`).
  ///
  /// Gửi chính hình tuyến OSRM làm `supportingPoints` để TomTom dựng lại đúng con
  /// đường đó, rồi đối chiếu từng khúc kẹt về chỉ số điểm trên tuyến của app.
  /// Tự làm mới 2 phút/lần. Không có key / mất mạng → không tô gì.

  RouteTrafficProvider call(NavRoute route) =>
      RouteTrafficProvider._(argument: route, from: this);

  @override
  String toString() => r'routeTrafficProvider';
}
