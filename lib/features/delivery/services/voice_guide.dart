import 'dart:math' as math;

import '../models/nav_route.dart';

/// Quyết định LÚC NÀO đọc câu GÌ khi dẫn đường — theo THỜI GIAN còn lại tới chỗ rẽ
/// (tính từ tốc độ hiện tại), không theo một mốc mét cố định.
///
/// Mỗi chỗ rẽ có tối đa 3 câu (giống cách Google Maps / Mapbox làm):
/// - Vừa rẽ xong mà chỗ rẽ kế còn xa (> 45 giây): "Đi tiếp 1,2 ki lô mét".
/// - Báo trước ~15 giây (trong khoảng 200–600 m): "Còn 200 mét, rẽ phải vào…".
///   Không còn đủ thời gian đọc trước câu báo ngay thì bỏ câu này.
/// - Báo ngay ~4 giây (trong khoảng 30–150 m): "Rẽ phải vào Cầu Giấy". Chỗ rẽ sau
///   nối tiếp trong < 10 giây thì gộp: "Rẽ phải vào Cầu Giấy, rồi rẽ trái".
///
/// Mốc theo tốc độ nhưng có chặn trên/dưới: đi trong phố (~50 km/h) báo ở ~200 m
/// rồi ~55 m như Google Maps; chạy thử tua nhanh cũng không báo xa quá 600 m.
class VoiceGuide {
  static const continueAfterS = 45.0;
  static const earlyS = 15.0;
  static const earlyMinM = 200.0;
  static const earlyMaxM = 600.0;
  static const nowS = 4.0;
  static const nowMinM = 30.0;
  static const nowMaxM = 150.0;

  /// Thời gian đọc xong một câu báo trước (để biết còn kịp đọc trước câu báo ngay).
  static const speechS = 4.0;
  static const chainS = 10.0;

  /// Đứng yên / bò chậm vẫn coi như ~15 km/h, khỏi chia cho 0 và khỏi báo sớm quá.
  static const minSpeedMps = 4.0;

  int _step = -1;
  bool _early = false;
  bool _now = false;

  /// Chỗ rẽ đã được nói gộp ở câu trước ("…, rồi rẽ trái") → không đọc lại.
  int _chained = -1;

  void reset() {
    _step = -1;
    _chained = -1;
    _early = false;
    _now = false;
  }

  /// Gọi mỗi lần có vị trí mới. Trả về câu cần đọc, hoặc null.
  String? update({
    required List<NavStep> steps,
    required int stepIndex,
    required double toStepM,
    required double speedMps,
  }) {
    if (steps.isEmpty) return null;
    final i = stepIndex.clamp(0, steps.length - 1);
    final step = steps[i];
    final speed = math.max(speedMps, minSpeedMps);
    final t = toStepM / speed;
    final arrive = step.type == 'arrive';

    if (i != _step) {
      _step = i;
      _early = i == _chained;
      _now = i == _chained;
      if (t > continueAfterS) return 'Đi tiếp ${spokenDistance(toStepM)}';
    }

    final nowAt = (speed * nowS).clamp(nowMinM, nowMaxM);
    final earlyAt = (speed * earlyS).clamp(earlyMinM, earlyMaxM);

    if (!_now && toStepM <= nowAt) {
      _now = true;
      _early = true;
      // Tới đích thì để câu "Bạn đã đến nơi" đọc — khỏi chen thêm một câu sát trước.
      if (arrive) return null;
      final chain = _chain(steps, i, speed);
      if (chain.isNotEmpty) _chained = i + 1;
      return step.instruction + chain;
    }

    if (!_early && toStepM <= earlyAt) {
      _early = true;
      // Đọc xong câu này mà đã tới mốc báo ngay → bỏ, chỉ còn câu báo ngay.
      if (toStepM - speed * speechS < nowAt) return null;
      return 'Còn ${spokenDistance(toStepM)}, ${_lower(step.instruction)}';
    }
    return null;
  }

  /// Chỗ rẽ sau nối liền (< 10 giây) → nói gộp để tài xế chuẩn bị.
  static String _chain(List<NavStep> steps, int i, double speed) {
    if (i + 1 >= steps.length) return '';
    if (steps[i].distanceM / speed >= chainS) return '';
    return ', rồi ${_lower(steps[i + 1].instruction)}';
  }

  static String _lower(String s) =>
      s.isEmpty ? s : s[0].toLowerCase() + s.substring(1);

  /// Đọc cho tự nhiên: làm tròn 50 m; từ 1 km đọc "1,2 ki lô mét".
  static String spokenDistance(double m) {
    if (m < 1000) {
      final r = math.max(50, (m / 50).round() * 50);
      return '$r mét';
    }
    final km = (m / 1000).toStringAsFixed(1).replaceAll('.0', '');
    return '${km.replaceAll('.', ',')} ki lô mét';
  }
}
