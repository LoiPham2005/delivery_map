import 'package:delivery_map/core/geo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  // Đi lên phía Bắc 300 m, quay đầu ở làn bên cạnh (cách ~12 m) rồi đi xuống.
  const lat0 = 21.0, lng0 = 105.8;
  const dLat = 300 / 110540, side = 12 / 103900;
  final uTurn = [
    const LatLng(lat0, lng0),
    const LatLng(lat0 + dLat, lng0),
    const LatLng(lat0 + dLat, lng0 + side),
    const LatLng(lat0, lng0 + side),
  ];

  test('U-turn: car near the turn stays on the outgoing leg', () {
    // Xe ở 80% chiều đi — sát chiều về chỉ 12 m nhưng chưa quay đầu.
    const car = LatLng(lat0 + dLat * 0.8, lng0);
    expect(advanceAlong(uTurn, 0, car).segment, 0);
  });

  test('U-turn: after passing the tip the car moves to the return leg', () {
    // Lần báo trước: 5 m trước đỉnh chiều đi; lần sau (GPS nhảy): 10 m dưới đỉnh
    // ở chiều về — không lần nào rơi đúng đoạn ngang 12 m ở đỉnh.
    const before = LatLng(lat0 + dLat - 5 / 110540, lng0);
    final seg = advanceAlong(uTurn, 0, before).segment;
    expect(seg, 0);
    const after = LatLng(lat0 + dLat - 10 / 110540, lng0 + side);
    expect(advanceAlong(uTurn, seg, after).segment, 2);
  });

  test('corner is kept until the car passes it', () {
    final corner = [
      const LatLng(lat0, lng0),
      const LatLng(lat0 + dLat, lng0),
      const LatLng(lat0 + dLat, lng0 + 0.003),
    ];
    // 5 m trước góc → vẫn đoạn 0, đường vẽ còn giữ điểm góc g[1].
    const car = LatLng(lat0 + dLat - 5 / 110540, lng0);
    expect(advanceAlong(corner, 0, car).segment, 0);
  });
}
