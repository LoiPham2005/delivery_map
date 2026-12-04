import 'dart:convert';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/place.dart';

part 'saved_places_notifier.g.dart';

/// Địa điểm người dùng tự lưu (kèm biểu tượng) — giữ lại sau khi tắt app.
@Riverpod(keepAlive: true)
class SavedPlacesNotifier extends _$SavedPlacesNotifier {
  static const _key = 'saved_places';

  @override
  List<Place> build() {
    _load();
    return const [];
  }

  Future<void> _load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return;
    try {
      state = [
        for (final j in jsonDecode(raw) as List)
          Place.fromJson((j as Map).cast<String, Object?>()),
      ];
    } catch (_) {
      // Dữ liệu hỏng → bỏ qua, coi như chưa lưu gì.
    }
  }

  Future<void> _persist() async => (await SharedPreferences.getInstance())
      .setString(_key, jsonEncode([for (final p in state) p.toJson()]));

  /// Lưu mới hoặc sửa tên / biểu tượng. Trả về bản đã lưu.
  Future<Place> save(Place p, {required String name, required PlaceIcon icon}) {
    final saved = p.copyWith(
      name: name,
      icon: icon,
      savedId: p.savedId ?? DateTime.now().microsecondsSinceEpoch.toString(),
    );
    state = [
      for (final e in state)
        if (e.savedId != saved.savedId) e,
      saved,
    ];
    return _persist().then((_) => saved);
  }

  Future<void> remove(String id) {
    state = [
      for (final e in state)
        if (e.savedId != id) e,
    ];
    return _persist();
  }
}
