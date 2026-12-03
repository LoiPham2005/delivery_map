import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/geo.dart';
import 'models/order.dart';
import 'providers/delivery_notifier.dart';
import 'providers/tracking_notifier.dart';

/// Báo cáo cuối ngày của tài xế.
class SummaryPage extends ConsumerWidget {
  const SummaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(deliveryProvider);
    final t = ref.watch(trackingProvider);
    final theme = Theme.of(context);
    final elapsed = d.startedAt == null
        ? null
        : (d.finishedAt ?? DateTime.now()).difference(d.startedAt!);
    final rate = d.orders.isEmpty
        ? 0
        : d.deliveredCount / d.orders.length * 100;

    return Scaffold(
      appBar: AppBar(title: const Text('Báo cáo cuối ngày')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.9,
            children: [
              _Tile(
                'Giao thành công',
                '${d.deliveredCount}/${d.orders.length}',
                '${rate.toStringAsFixed(0)}%',
                const Color(0xFF2E7D32),
              ),
              _Tile(
                'Thất bại',
                '${d.failedCount}',
                'đơn',
                theme.colorScheme.error,
              ),
              _Tile(
                'Tiền thu hộ',
                formatMoney(d.codCollected),
                'trên ${formatMoney(d.codTotal)}',
                const Color(0xFFE65100),
              ),
              _Tile(
                'Quãng đường',
                formatKm(t.drivenM),
                elapsed == null
                    ? ''
                    : formatDuration(elapsed.inSeconds.toDouble()),
                theme.colorScheme.primary,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Chi tiết', style: theme.textTheme.titleMedium),
          for (final o in d.stops)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                switch (o.status) {
                  OrderStatus.delivered => Icons.check_circle,
                  OrderStatus.failed => Icons.cancel,
                  OrderStatus.pending => Icons.radio_button_unchecked,
                },
                color: switch (o.status) {
                  OrderStatus.delivered => const Color(0xFF2E7D32),
                  OrderStatus.failed => theme.colorScheme.error,
                  OrderStatus.pending => Colors.grey,
                },
              ),
              title: Text('${o.code} · ${o.customerName}'),
              subtitle: Text(switch (o.status) {
                OrderStatus.delivered =>
                  'Giao lúc ${formatTime(o.proof!.at)}'
                      '${o.codAmount > 0 ? ' · thu ${formatMoney(o.codAmount)}' : ''}',
                OrderStatus.failed => o.proof!.failReason!.label,
                OrderStatus.pending => 'Chưa xử lý',
              }),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () {
              ref.read(trackingProvider.notifier).stop();
              ref.read(deliveryProvider.notifier).reset();
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.restart_alt),
            label: const Text('Bắt đầu ngày mới'),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.title, this.value, this.sub, this.color);
  final String title;
  final String value;
  final String sub;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(title, style: Theme.of(context).textTheme.bodySmall),
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(color: color),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        Text(sub, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}
