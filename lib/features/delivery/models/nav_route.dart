import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

/// Một bước rẽ trong chỉ đường (lấy từ OSRM `steps`).
class NavStep {
  const NavStep({
    required this.type,
    required this.modifier,
    required this.road,
    required this.location,
    required this.distanceM,
    this.exit,
  });

  final String type;
  final String? modifier;
  final String road;

  /// Điểm phải rẽ.
  final LatLng location;

  /// Quãng đường đi tiếp sau khi rẽ (tới bước kế).
  final double distanceM;
  final int? exit;

  String get _onto => road.isEmpty ? '' : ' vào $road';

  /// Câu chỉ dẫn tiếng Việt.
  String get instruction {
    switch (type) {
      case 'depart':
        return road.isEmpty ? 'Bắt đầu đi' : 'Đi theo $road';
      case 'arrive':
        return 'Đã đến nơi';
      case 'roundabout':
      case 'rotary':
        return exit == null
            ? 'Đi vào vòng xuyến$_onto'
            : 'Tại vòng xuyến, đi lối ra thứ $exit$_onto';
      case 'new name':
      case 'continue':
        if (modifier == null || modifier == 'straight') {
          return 'Đi thẳng$_onto';
        }
    }
    return switch (modifier) {
      'left' => 'Rẽ trái$_onto',
      'right' => 'Rẽ phải$_onto',
      'slight left' => 'Chếch sang trái$_onto',
      'slight right' => 'Chếch sang phải$_onto',
      'sharp left' => 'Rẽ gắt sang trái$_onto',
      'sharp right' => 'Rẽ gắt sang phải$_onto',
      'uturn' => 'Quay đầu$_onto',
      _ => 'Đi thẳng$_onto',
    };
  }

  IconData get icon {
    if (type == 'arrive') return Icons.flag_rounded;
    if (type == 'roundabout' || type == 'rotary') {
      return Icons.roundabout_right_rounded;
    }
    return switch (modifier) {
      'left' => Icons.turn_left_rounded,
      'right' => Icons.turn_right_rounded,
      'slight left' => Icons.turn_slight_left_rounded,
      'slight right' => Icons.turn_slight_right_rounded,
      'sharp left' => Icons.turn_sharp_left_rounded,
      'sharp right' => Icons.turn_sharp_right_rounded,
      'uturn' => Icons.u_turn_left_rounded,
      _ => Icons.straight_rounded,
    };
  }
}

/// Đường đi từ vị trí hiện tại tới 1 điểm giao.
class NavRoute {
  const NavRoute({
    required this.geometry,
    required this.steps,
    required this.distanceM,
    required this.durationS,
  });

  final List<LatLng> geometry;
  final List<NavStep> steps;
  final double distanceM;
  final double durationS;
}
