import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'connectivity.g.dart';

/// Máy có đang bật mạng (Wi-Fi / dữ liệu di động / dây) không.
///
/// Chỉ biết máy có NỐI mạng hay không — Wi-Fi có nhưng không vào được internet thì
/// vẫn báo `true`. Đủ cho việc nhắc người dùng bật mạng.
@Riverpod(keepAlive: true)
Stream<bool> online(Ref ref) async* {
  final c = Connectivity();
  bool isOnline(List<ConnectivityResult> r) =>
      r.any((e) => e != ConnectivityResult.none);
  yield isOnline(await c.checkConnectivity());
  yield* c.onConnectivityChanged.map(isOnline).distinct();
}
