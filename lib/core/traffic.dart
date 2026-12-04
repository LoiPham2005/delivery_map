import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'traffic.g.dart';

/// API key TomTom (miễn phí ~2.500 lượt/ngày, developer.tomtom.com).
///
/// Không ghi thẳng vào code: truyền lúc build bằng
/// `--dart-define-from-file=env.json` (file env.json không đưa lên git).
const tomtomKey = String.fromEnvironment('TOMTOM_KEY');

bool get hasTrafficKey => tomtomKey.isNotEmpty;

/// Ô bản đồ "luồng giao thông" của TomTom: đường xanh = thông, vàng/cam = chậm,
/// đỏ = kẹt (so với tốc độ bình thường của chính con đường đó). Nền trong suốt →
/// đè lên bản đồ hiện có.
String trafficTileUrl({required bool dark}) =>
    'https://api.tomtom.com/traffic/map/4/tile/flow/'
    '${dark ? 'relative0-dark' : 'relative0'}/{z}/{x}/{y}.png'
    '?key=$tomtomKey';

/// Bật / tắt lớp giao thông — nhớ lại sau khi tắt app.
@Riverpod(keepAlive: true)
class TrafficNotifier extends _$TrafficNotifier {
  static const _key = 'traffic_layer';

  @override
  bool build() {
    SharedPreferences.getInstance().then((p) {
      final saved = p.getBool(_key) ?? false;
      if (saved && hasTrafficKey) state = true;
    });
    return false;
  }

  Future<void> set(bool on) async {
    state = on && hasTrafficKey;
    (await SharedPreferences.getInstance()).setBool(_key, state);
  }
}
