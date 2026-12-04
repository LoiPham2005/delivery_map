import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/format.dart';
import '../../core/geo.dart';
import '../../design/app_theme.dart';
import 'models/order.dart';
import 'order_detail_page.dart';
import 'providers/delivery_notifier.dart';
import 'providers/navigation_notifier.dart';

/// Báo cáo cuối ngày của tài xế.
class SummaryPage extends ConsumerWidget {
  const SummaryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(deliveryProvider);
    final nav = ref.watch(navigationProvider);
    final text = Theme.of(context).textTheme;
    final total = d.orders.length;
    final rate = total == 0 ? 0.0 : d.deliveredCount / total;
    final elapsed = d.startedAt == null
        ? null
        : (d.finishedAt ?? DateTime.now()).difference(d.startedAt!);

    return Scaffold(
      appBar: AppBar(title: const Text('Báo cáo hôm nay')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          // Thẻ lớn: tỉ lệ thành công.
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: AppColors.brandGradient,
              borderRadius: BorderRadius.circular(24),
              boxShadow: AppShadows.card,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: rate),
                        duration: const Duration(milliseconds: 900),
                        curve: Curves.easeOutCubic,
                        builder: (_, v, _) => CircularProgressIndicator(
                          value: v,
                          strokeWidth: 9,
                          strokeCap: StrokeCap.round,
                          backgroundColor: Colors.white24,
                          valueColor: const AlwaysStoppedAnimation(
                            Colors.white,
                          ),
                          constraints: const BoxConstraints.tightFor(
                            width: 92,
                            height: 92,
                          ),
                        ),
                      ),
                      Text(
                        '${(rate * 100).round()}%',
                        style: text.titleLarge?.copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Giao thành công',
                        style: text.bodyMedium?.copyWith(color: Colors.white70),
                      ),
                      Text(
                        '${d.deliveredCount}/$total đơn',
                        style: text.headlineSmall?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        d.pendingCount > 0
                            ? 'Còn ${d.pendingCount} đơn chưa giao'
                            : 'Đã xong cả ngày 🎉',
                        style: text.bodySmall?.copyWith(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ).animate().fadeIn().slideY(begin: 0.1),
          const SizedBox(height: 12),
          Row(
            children: [
              _Stat(
                icon: Icons.payments_rounded,
                color: AppColors.accent,
                label: 'Tiền thu hộ',
                value: formatMoney(d.codCollected),
                sub: 'trên ${formatMoney(d.codTotal)}',
              ),
              const SizedBox(width: 12),
              _Stat(
                icon: Icons.route_rounded,
                color: AppColors.brand,
                label: 'Quãng đường',
                value: formatKm(nav.drivenM),
                sub: elapsed == null
                    ? 'chưa chạy'
                    : formatDuration(elapsed.inSeconds.toDouble()),
              ),
            ],
          ).animate(delay: 100.ms).fadeIn().slideY(begin: 0.1),
          const SizedBox(height: 20),
          Text('Chi tiết từng đơn', style: text.titleMedium),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              children: [
                for (final (i, o) in d.stops.indexed) ...[
                  if (i > 0) const Divider(indent: 60),
                  ListTile(
                    // Chạm để xem chi tiết: ảnh, chữ ký, vị trí lúc xác nhận.
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => OrderDetailPage(orderId: o.id),
                      ),
                    ),
                    leading: Icon(
                      switch (o.status) {
                        OrderStatus.delivered => Icons.check_circle_rounded,
                        OrderStatus.failed => Icons.cancel_rounded,
                        OrderStatus.pending =>
                          Icons.radio_button_unchecked_rounded,
                      },
                      color: switch (o.status) {
                        OrderStatus.delivered => AppColors.success,
                        OrderStatus.failed => AppColors.danger,
                        OrderStatus.pending => AppColors.line,
                      },
                      size: 28,
                    ),
                    title: Text(
                      o.customerName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(switch (o.status) {
                      OrderStatus.delivered =>
                        'Giao lúc ${formatTime(o.proof!.at)}',
                      OrderStatus.failed => o.proof!.failReason!.label,
                      OrderStatus.pending => 'Chưa giao',
                    }),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (o.codAmount > 0) _money(o),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.muted,
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () {
              ref.read(navigationProvider.notifier).reset();
              ref.read(deliveryProvider.notifier).reset();
              Navigator.of(context).pop();
            },
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text('Làm lại từ đầu (demo)'),
          ),
        ],
      ),
    );
  }
}

Widget _money(Order o) => Text(
  formatMoney(o.codAmount),
  style: TextStyle(
    fontWeight: FontWeight.w600,
    color: o.status == OrderStatus.delivered
        ? AppColors.success
        : AppColors.muted,
    decoration: o.status == OrderStatus.failed
        ? TextDecoration.lineThrough
        : null,
  ),
);

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.sub,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String sub;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(height: 10),
            Text(label, style: text.bodySmall),
            Text(
              value,
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Text(sub, style: text.bodySmall?.copyWith(fontSize: 11)),
          ],
        ),
      ),
    );
  }
}
