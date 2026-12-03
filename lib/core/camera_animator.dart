import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

/// Di chuyển camera bản đồ mượt (kiểu "bay tới" của Google Maps) bằng 1 AnimationController.
///
/// Đi xa thì thu nhỏ ở giữa đường rồi phóng to lại — mắt theo kịp, không bị "nhảy".
class CameraAnimator {
  CameraAnimator(this.map, this.controller) {
    controller.addListener(_tick);
  }

  final MapController map;
  final AnimationController controller;

  LatLng _fromC = const LatLng(0, 0), _toC = const LatLng(0, 0);
  double _fromZ = 0, _toZ = 0, _fromR = 0, _toR = 0, _dip = 0;
  Curve _curve = Curves.easeInOutCubic;

  /// Bay tới [center]/[zoom]/[rotation].
  void flyTo(
    LatLng center,
    double zoom, {
    double rotation = 0,
    Duration duration = const Duration(milliseconds: 700),
    Curve curve = Curves.easeInOutCubic,
  }) {
    final cam = map.camera;
    _fromC = cam.center;
    _fromZ = cam.zoom;
    _fromR = cam.rotation;
    _toC = center;
    _toZ = zoom;
    // Xoay theo đường ngắn nhất (vd 350° → 10° chỉ quay 20°).
    var dr = (rotation - _fromR) % 360;
    if (dr > 180) dr -= 360;
    if (dr < -180) dr += 360;
    _toR = _fromR + dr;

    // Khoảng cách tính theo pixel ở mức zoom thấp hơn → quyết định có "nhún" zoom không.
    final p1 = cam.projectAtZoom(_fromC, math.min(_fromZ, _toZ));
    final p2 = cam.projectAtZoom(_toC, math.min(_fromZ, _toZ));
    final px = (p1 - p2).distance;
    final screen = cam.nonRotatedSize.shortestSide;
    _dip = px > screen
        ? math.min(2.5, math.log(px / screen) / math.ln2 + 0.5)
        : 0;

    _curve = curve;
    controller
      ..duration = duration
      ..forward(from: 0);
  }

  /// Bay tới khung vừa đủ các điểm.
  void fitBounds(
    List<LatLng> pts,
    EdgeInsets padding, {
    double maxZoom = 17,
    Duration duration = const Duration(milliseconds: 750),
  }) {
    if (pts.isEmpty) return;
    if (pts.length == 1) {
      flyTo(pts.first, 16, duration: duration);
      return;
    }
    // Tính camera đích với hướng bắc lên trên.
    final target = CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(pts),
      padding: padding,
      maxZoom: maxZoom,
    ).fit(map.camera.withRotation(0));
    flyTo(target.center, target.zoom, duration: duration);
  }

  void stop() => controller.stop();

  void _tick() {
    final t = _curve.transform(controller.value);
    final lat = _fromC.latitude + (_toC.latitude - _fromC.latitude) * t;
    final lng = _fromC.longitude + (_toC.longitude - _fromC.longitude) * t;
    final zoom = _fromZ + (_toZ - _fromZ) * t - _dip * math.sin(math.pi * t);
    final rot = _fromR + (_toR - _fromR) * t;
    map.moveAndRotate(LatLng(lat, lng), zoom, rot);
  }
}
