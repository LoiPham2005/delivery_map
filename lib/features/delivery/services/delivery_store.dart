import 'dart:io';
import 'dart:typed_data';

import 'package:latlong2/latlong.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:sqflite/sqflite.dart';

import '../models/order.dart';

part 'delivery_store.g.dart';

@Riverpod(keepAlive: true)
DeliveryStore deliveryStore(Ref ref) => DeliveryStore();

/// Kết quả giao của một đơn đọc từ máy.
typedef SavedResult = ({OrderStatus status, DeliveryProof proof});

/// Lưu kết quả giao hàng xuống SQLite trên máy: tắt app mở lại vẫn còn (chỉ mất khi
/// xoá dữ liệu app / gỡ app, hoặc bấm "Làm lại từ đầu").
///
/// Đơn hàng vẫn là dữ liệu mẫu; ở đây chỉ lưu phần thay đổi: trạng thái, giờ, lý do,
/// vị trí lúc xác nhận, ảnh (chép vào thư mục riêng của app) và chữ ký.
class DeliveryStore {
  Database? _db;

  Future<Database> _open() async => _db ??= await openDatabase(
    p.join(await getDatabasesPath(), 'goroute.db'),
    version: 1,
    onCreate: (db, _) => db.execute('''
      CREATE TABLE delivery_results (
        order_id    TEXT PRIMARY KEY,
        status      TEXT NOT NULL,
        at          INTEGER NOT NULL,
        photo_path  TEXT,
        signature   BLOB,
        fail_reason TEXT,
        lat         REAL,
        lng         REAL
      )
    '''),
  );

  Future<Map<String, SavedResult>> loadAll() async {
    final db = await _open();
    final rows = await db.query('delivery_results');
    return {
      for (final r in rows)
        r['order_id']! as String: (
          status: OrderStatus.values.byName(r['status']! as String),
          proof: DeliveryProof(
            at: DateTime.fromMillisecondsSinceEpoch(r['at']! as int),
            photoPath: r['photo_path'] as String?,
            signature: r['signature'] as Uint8List?,
            failReason: FailReason.values
                .where((e) => e.name == r['fail_reason'])
                .firstOrNull,
            location: r['lat'] == null
                ? null
                : LatLng(
                    (r['lat']! as num).toDouble(),
                    (r['lng']! as num).toDouble(),
                  ),
          ),
        ),
    };
  }

  Future<void> save(
    String orderId,
    OrderStatus status,
    DeliveryProof proof,
  ) async {
    final db = await _open();
    await db.insert('delivery_results', {
      'order_id': orderId,
      'status': status.name,
      'at': proof.at.millisecondsSinceEpoch,
      'photo_path': proof.photoPath,
      'signature': proof.signature,
      'fail_reason': proof.failReason?.name,
      'lat': proof.location?.latitude,
      'lng': proof.location?.longitude,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Xoá hết kết quả + ảnh đã chép (nút "Làm lại từ đầu").
  Future<void> clear() async {
    final db = await _open();
    await db.delete('delivery_results');
    final dir = await _photoDir();
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// Ảnh từ camera / thư viện nằm ở thư mục tạm, hệ điều hành có thể dọn → chép vào
  /// thư mục riêng của app để mở lại app vẫn xem được.
  Future<String?> keepPhoto(String? tempPath, String orderId) async {
    if (tempPath == null) return null;
    try {
      final dir = await _photoDir();
      await dir.create(recursive: true);
      final ext = p.extension(tempPath).isEmpty
          ? '.jpg'
          : p.extension(tempPath);
      final dest = p.join(
        dir.path,
        '${orderId}_${DateTime.now().millisecondsSinceEpoch}$ext',
      );
      await File(tempPath).copy(dest);
      return dest;
    } catch (_) {
      return tempPath; // chép lỗi thì vẫn dùng ảnh tạm, không làm hỏng việc giao
    }
  }

  Future<Directory> _photoDir() async => Directory(
    p.join((await getApplicationDocumentsDirectory()).path, 'delivery_photos'),
  );
}
