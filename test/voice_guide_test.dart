import 'package:delivery_map/features/delivery/models/nav_route.dart';
import 'package:delivery_map/features/delivery/services/voice_guide.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

NavStep _turn(String modifier, String road, double distanceAfterM) => NavStep(
  type: 'turn',
  modifier: modifier,
  road: road,
  location: const LatLng(21, 105.8),
  distanceM: distanceAfterM,
);

const _arrive = NavStep(
  type: 'arrive',
  modifier: 'right',
  road: '',
  location: LatLng(21, 105.8),
  distanceM: 0,
);

/// Cho xe chạy từ [fromM] mét trước chỗ rẽ về 0, mỗi lần cập nhật đi [stepM] mét;
/// gom mọi câu được đọc.
List<String> _drive(
  VoiceGuide g,
  List<NavStep> steps, {
  required double fromM,
  required double speed,
  double stepM = 5,
}) {
  final said = <String>[];
  for (var d = fromM; d >= 0; d -= stepM) {
    final s = g.update(steps: steps, stepIndex: 0, toStepM: d, speedMps: speed);
    if (s != null) said.add(s);
  }
  return said;
}

void main() {
  test('city speed: continue, early warning, then turn now', () {
    final g = VoiceGuide();
    final steps = [_turn('right', 'Cầu Giấy', 500), _arrive];
    // 50 km/h ≈ 14 m/s, chỗ rẽ cách 1,5 km.
    final said = _drive(g, steps, fromM: 1500, speed: 14);
    expect(said, [
      'Đi tiếp 1,5 ki lô mét',
      'Còn 200 mét, rẽ phải vào Cầu Giấy',
      'Rẽ phải vào Cầu Giấy',
    ]);
  });

  test('fast: warnings move further away so there is time to speak', () {
    final g = VoiceGuide();
    final steps = [_turn('left', 'Láng Hạ', 800), _arrive];
    // ~4× chạy thử: 89 m/s → mốc bị chặn: báo trước ≤ 600 m, báo ngay ≤ 150 m.
    final said = _drive(g, steps, fromM: 5000, speed: 89, stepM: 9);
    expect(said.length, 3);
    expect(said[1], 'Còn 600 mét, rẽ trái vào Láng Hạ');
    // Đoạn sau chỗ rẽ chỉ 800 m ≈ 9 s ở tốc độ này → gộp luôn câu điểm giao.
    expect(said[2], 'Rẽ trái vào Láng Hạ, rồi điểm giao ở bên phải');
  });

  test('no early warning when it is already too close', () {
    final g = VoiceGuide();
    final steps = [_turn('left', 'Kim Mã', 300), _arrive];
    // Mới thấy chỗ rẽ khi chỉ còn 100 m ở 14 m/s → không kịp báo trước, chỉ báo ngay.
    final said = _drive(g, steps, fromM: 100, speed: 14);
    expect(said, ['Rẽ trái vào Kim Mã']);
  });

  test('close turns are chained and the second one is not repeated', () {
    final g = VoiceGuide();
    final steps = [
      _turn('right', 'Cầu Giấy', 60), // rẽ xong 60 m lại rẽ (≈ 4 s)
      _turn('left', 'Xuân Thủy', 900),
      _arrive,
    ];
    final first = _drive(g, steps, fromM: 120, speed: 14);
    expect(first.last, 'Rẽ phải vào Cầu Giấy, rồi rẽ trái vào Xuân Thủy');
    // Sang chỗ rẽ thứ 2: không đọc lại "Rẽ trái vào Xuân Thủy".
    final second = <String>[];
    for (var d = 60.0; d >= 0; d -= 5) {
      final s = g.update(steps: steps, stepIndex: 1, toStepM: d, speedMps: 14);
      if (s != null) second.add(s);
    }
    expect(second, isEmpty);
  });

  test('arrive step: early notice only, arrival message is left to caller', () {
    final g = VoiceGuide();
    final said = _drive(g, const [_arrive], fromM: 400, speed: 14);
    expect(said, ['Còn 200 mét, điểm giao ở bên phải']);
  });
}
