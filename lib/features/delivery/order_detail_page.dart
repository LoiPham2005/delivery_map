import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/geo.dart';
import '../../design/app_theme.dart';
import 'models/order.dart';
import 'providers/delivery_notifier.dart';

/// Xa địa chỉ hơn mức này lúc xác nhận thì đánh dấu cần đối soát.
const _farM = 200.0;

/// Chi tiết một đơn: thông tin đơn + bằng chứng giao (ảnh, chữ ký, vị trí lúc xác nhận).
class OrderDetailPage extends ConsumerWidget {
  const OrderDetailPage({required this.orderId, super.key});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(deliveryProvider);
    final o = d.orders.where((e) => e.id == orderId).firstOrNull;
    if (o == null) return const Scaffold();
    final index = d.stops.indexOf(o);
    final proof = o.proof;
    final distance = proof?.location == null
        ? null
        : metersBetween(proof!.location!, o.location);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            const Text('Chi tiết đơn'),
            Text(
              o.code,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: AppColors.muted),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _StatusBadge(o.status),
                    const Spacer(),
                    if (index >= 0)
                      Text(
                        'Điểm thứ ${index + 1}/${d.stops.length}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            o.customerName,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            o.address,
                            style: const TextStyle(color: AppColors.muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Gọi khách',
                      onPressed: () =>
                          launchUrl(Uri(scheme: 'tel', path: o.phone)),
                      icon: const Icon(Icons.call_rounded),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _Card(
            title: 'Thông tin đơn',
            child: Column(
              children: [
                _Row('Mã đơn', o.code),
                _Row('Số điện thoại', o.phone),
                _Row(
                  'Tiền thu hộ',
                  o.codAmount > 0
                      ? formatMoney(o.codAmount)
                      : 'Đã thanh toán trước',
                  valueColor: o.codAmount > 0 ? AppColors.accent : null,
                ),
                _Row(
                  'Hạn giao',
                  o.dueBy == null
                      ? 'Trong ngày'
                      : 'Trước ${formatTime(o.dueBy!)}',
                ),
                if (o.note != null) _Row('Ghi chú', o.note!),
              ],
            ),
          ),
          if (proof != null) ...[
            const SizedBox(height: 12),
            _Card(
              title: o.status == OrderStatus.failed
                  ? 'Kết quả: không giao được'
                  : 'Kết quả giao hàng',
              child: Column(
                children: [
                  _Row(
                    o.status == OrderStatus.failed
                        ? 'Thời điểm báo'
                        : 'Giao lúc',
                    formatTime(proof.at),
                  ),
                  if (proof.failReason != null)
                    _Row(
                      'Lý do',
                      proof.failReason!.label,
                      valueColor: AppColors.danger,
                    ),
                  if (o.status == OrderStatus.delivered && o.codAmount > 0)
                    _Row(
                      'Đã thu',
                      formatMoney(o.codAmount),
                      valueColor: AppColors.success,
                    ),
                  _Row(
                    'Cách địa chỉ lúc xác nhận',
                    distance == null ? 'Không có vị trí' : formatKm(distance),
                    valueColor: distance != null && distance > _farM
                        ? AppColors.danger
                        : null,
                  ),
                  if (proof.location != null) ...[
                    const SizedBox(height: 10),
                    _ProofMap(
                      address: o.location,
                      confirmedAt: proof.location!,
                    ),
                    if (distance! > _farM)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text(
                          'Xác nhận khi đang ở xa địa chỉ — cần đối soát với khách.',
                          style: TextStyle(color: AppColors.danger),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
          if (o.status == OrderStatus.delivered) ...[
            const SizedBox(height: 12),
            _Card(
              title: 'Ảnh hàng đã giao',
              child: proof?.photoPath == null
                  ? const _Empty('Không chụp ảnh')
                  : GestureDetector(
                      onTap: () => _openFull(
                        context,
                        Image.file(File(proof.photoPath!)),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.file(
                          File(proof!.photoPath!),
                          height: 220,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const _Empty('Không mở được ảnh'),
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            _Card(
              title: 'Chữ ký người nhận',
              child: proof?.signature == null
                  ? const _Empty('Khách không ký')
                  : GestureDetector(
                      onTap: () => _openFull(
                        context,
                        ColoredBox(
                          color: Colors.white,
                          child: Image.memory(proof.signature!),
                        ),
                      ),
                      child: Container(
                        height: 150,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: AppColors.line, width: 1.5),
                        ),
                        padding: const EdgeInsets.all(8),
                        child: Image.memory(proof!.signature!),
                      ),
                    ),
            ),
          ],
          if (o.isPending) ...[
            const SizedBox(height: 12),
            const _Card(child: _Empty('Đơn chưa giao — chưa có ảnh, chữ ký')),
          ],
        ],
      ),
    );
  }

  /// Xem ảnh / chữ ký to, phóng to bằng 2 ngón.
  static void _openFull(BuildContext context, Widget child) => showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (context) => GestureDetector(
      onTap: () => Navigator.pop(context),
      child: InteractiveViewer(maxScale: 5, child: Center(child: child)),
    ),
  );
}

/// Bản đồ nhỏ: địa chỉ khách (ghim cam) và chỗ tài xế bấm xác nhận (chấm xanh).
class _ProofMap extends StatelessWidget {
  const _ProofMap({required this.address, required this.confirmedAt});
  final LatLng address;
  final LatLng confirmedAt;

  @override
  Widget build(BuildContext context) {
    final same = metersBetween(address, confirmedAt) < 5;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 170,
        child: FlutterMap(
          options: MapOptions(
            initialCameraFit: same
                ? null
                : CameraFit.coordinates(
                    coordinates: [address, confirmedAt],
                    padding: const EdgeInsets.all(40),
                    maxZoom: 18,
                  ),
            initialCenter: address,
            initialZoom: 17,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.none,
            ),
          ),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'com.loipd.delivery_map',
              retinaMode: RetinaMode.isHighDensity(context),
            ),
            MarkerLayer(
              markers: [
                Marker(
                  point: address,
                  width: 30,
                  height: 30,
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: AppColors.accent,
                    size: 30,
                  ),
                ),
                Marker(
                  point: confirmedAt,
                  width: 18,
                  height: 18,
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1A73E8),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                  ),
                ),
              ],
            ),
            const Align(
              alignment: Alignment.bottomLeft,
              child: Padding(padding: EdgeInsets.all(8), child: _Legend()),
            ),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(10),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.location_on_rounded, color: AppColors.accent, size: 16),
        Text(' Địa chỉ   ', style: TextStyle(fontSize: 12)),
        Icon(Icons.circle, color: Color(0xFF1A73E8), size: 12),
        Text(' Chỗ xác nhận', style: TextStyle(fontSize: 12)),
      ],
    ),
  );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge(this.status);
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, icon, color) = switch (status) {
      OrderStatus.delivered => (
        'Đã giao',
        Icons.check_circle_rounded,
        AppColors.success,
      ),
      OrderStatus.failed => (
        'Không giao được',
        Icons.cancel_rounded,
        AppColors.danger,
      ),
      OrderStatus.pending => (
        'Chưa giao',
        Icons.schedule_rounded,
        AppColors.muted,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 16),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.title});
  final Widget child;
  final String? title;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      boxShadow: AppShadows.card,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(title!, style: Theme.of(context).textTheme.titleSmall),
          ),
        child,
      ],
    ),
  );
}

/// Một dòng "nhãn — giá trị".
class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.valueColor});
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 5,
          child: Text(label, style: const TextStyle(color: AppColors.muted)),
        ),
        const SizedBox(width: 12),
        // Expanded (không phải Flexible): ô giá trị luôn rộng hết phần của nó nên
        // chữ canh phải sát mép thẻ — Flexible co theo chữ, chữ ngắn bị lệch vào giữa.
        Expanded(
          flex: 6,
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: valueColor ?? AppColors.ink,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    height: 70,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColors.bg,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Text(text, style: const TextStyle(color: AppColors.muted)),
  );
}
