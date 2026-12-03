import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/format.dart';
import '../../../core/geo.dart';
import '../models/order.dart';
import '../providers/delivery_notifier.dart';
import '../providers/tracking_notifier.dart';

/// Nội dung bảng kéo lên ở đáy màn bản đồ: tóm tắt tuyến, nút điều khiển, danh sách điểm.
class RoutePanel extends ConsumerWidget {
  const RoutePanel({
    required this.scrollController,
    required this.onOrderTap,
    required this.onOptimize,
    required this.onStart,
    required this.onShowSummary,
    super.key,
  });

  final ScrollController scrollController;
  final void Function(Order order) onOrderTap;
  final VoidCallback onOptimize;
  final void Function(TrackingSource source) onStart;
  final VoidCallback onShowSummary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(deliveryProvider);
    final stops = d.stops;
    final etas = d.etas;
    final next = d.nextStop;

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Center(
          child: Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        switch (d.phase) {
          TripPhase.planning => _PlanningHeader(
            onOptimize: onOptimize,
            onStart: onStart,
          ),
          TripPhase.running => const _RunningHeader(),
          TripPhase.finished => _FinishedHeader(onShowSummary: onShowSummary),
        },
        const SizedBox(height: 12),
        Text(
          d.plan == null ? 'Đơn theo thứ tự tạo' : 'Thứ tự ghé',
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < stops.length; i++)
          _StopTile(
            index: i,
            order: stops[i],
            eta: i < etas.length ? etas[i] : null,
            isNext: d.phase == TripPhase.running && stops[i].id == next?.id,
            onTap: () => onOrderTap(stops[i]),
          ),
      ],
    );
  }
}

class _PlanningHeader extends ConsumerWidget {
  const _PlanningHeader({required this.onOptimize, required this.onStart});
  final VoidCallback onOptimize;
  final void Function(TrackingSource source) onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(deliveryProvider);
    final plan = d.plan;
    final theme = Theme.of(context);

    if (plan == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${d.orders.length} đơn chờ giao',
            style: theme.textTheme.titleLarge,
          ),
          Text(
            'Thu hộ (COD): ${formatMoney(d.codTotal)}',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: d.optimizing ? null : onOptimize,
            icon: d.optimizing
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome),
            label: Text(d.optimizing ? 'Đang tính tuyến…' : 'Tối ưu tuyến'),
          ),
        ],
      );
    }

    final saving = plan.savingPercent;
    final back = d.etas.isEmpty
        ? null
        : d.etas.last.add(
            serviceTimePerStop +
                Duration(seconds: plan.legs.last.durationS.round()),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _Stat(icon: Icons.route, value: formatKm(plan.distanceM)),
            _Stat(
              icon: Icons.schedule,
              value: formatDuration(
                plan.durationS +
                    serviceTimePerStop.inSeconds * plan.orderIds.length,
              ),
            ),
            if (back != null)
              _Stat(icon: Icons.warehouse, value: 'Về ${formatTime(back)}'),
          ],
        ),
        if (saving != null && saving > 0) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFE8F5E9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              'Ngắn hơn ${formatKm(plan.unoptimizedDistanceM! - plan.distanceM)} '
              '(${saving.toStringAsFixed(0)}%) so với đi theo thứ tự tạo đơn',
              style: const TextStyle(color: Color(0xFF1B5E20)),
            ),
          ),
        ],
        if (!plan.fromRoadNetwork) ...[
          const SizedBox(height: 8),
          Text(
            'Không kết nối được máy chủ chỉ đường — tuyến tính tạm theo đường chim bay.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => onStart(TrackingSource.gps),
                icon: const Icon(Icons.gps_fixed),
                label: const Text('GPS'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: () => onStart(TrackingSource.simulated),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Bắt đầu (giả lập)'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RunningHeader extends ConsumerWidget {
  const _RunningHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(deliveryProvider);
    final t = ref.watch(trackingProvider);
    final tracking = ref.read(trackingProvider.notifier);
    final done = d.orders.length - d.pendingCount;
    final next = d.nextStop;
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Đã xử lý $done/${d.orders.length} đơn',
                style: theme.textTheme.titleMedium,
              ),
            ),
            Text(
              'Đã chạy ${formatKm(t.drivenM)}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 6),
        LinearProgressIndicator(
          value: done / d.orders.length,
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
        ),
        const SizedBox(height: 10),
        if (next != null && t.position != null)
          Text(
            'Tiếp theo: ${next.customerName} · cách '
            '${formatKm(metersBetween(t.position!, next.location))}',
            style: theme.textTheme.bodyMedium,
          )
        else if (next == null)
          Text(
            'Đã xong mọi đơn — quay về kho',
            style: theme.textTheme.bodyMedium,
          ),
        if (t.error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              t.error!,
              style: TextStyle(color: theme.colorScheme.error),
            ),
          ),
        if (t.source == TrackingSource.simulated) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              IconButton.filledTonal(
                onPressed: tracking.togglePause,
                icon: Icon(t.paused ? Icons.play_arrow : Icons.pause),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 1, label: Text('x1')),
                    ButtonSegment(value: 5, label: Text('x5')),
                    ButtonSegment(value: 20, label: Text('x20')),
                    ButtonSegment(value: 60, label: Text('x60')),
                  ],
                  selected: {t.speedFactor},
                  onSelectionChanged: (s) => tracking.setSpeed(s.first),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _FinishedHeader extends ConsumerWidget {
  const _FinishedHeader({required this.onShowSummary});
  final VoidCallback onShowSummary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(deliveryProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Đã về kho · ${d.deliveredCount} giao thành công, ${d.failedCount} thất bại',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        FilledButton.icon(
          onPressed: onShowSummary,
          icon: const Icon(Icons.assessment_outlined),
          label: const Text('Xem báo cáo cuối ngày'),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.value});
  final IconData icon;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Row(
      children: [
        Icon(icon, size: 18, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            value,
            style: Theme.of(context).textTheme.titleSmall,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    ),
  );
}

class _StopTile extends StatelessWidget {
  const _StopTile({
    required this.index,
    required this.order,
    required this.eta,
    required this.isNext,
    required this.onTap,
  });

  final int index;
  final Order order;
  final DateTime? eta;
  final bool isNext;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final late =
        order.isPending &&
        eta != null &&
        order.dueBy != null &&
        eta!.isAfter(order.dueBy!);
    final statusText = switch (order.status) {
      OrderStatus.delivered => 'Đã giao ${formatTime(order.proof!.at)}',
      OrderStatus.failed => order.proof!.failReason!.label,
      OrderStatus.pending => eta == null ? null : 'Dự kiến ${formatTime(eta!)}',
    };

    return ListTile(
      contentPadding: EdgeInsets.zero,
      onTap: onTap,
      tileColor: isNext ? const Color(0xFFFFF3E0) : null,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: switch (order.status) {
          OrderStatus.delivered => const Color(0xFF2E7D32),
          OrderStatus.failed => theme.colorScheme.error,
          OrderStatus.pending =>
            isNext ? const Color(0xFFF57C00) : theme.colorScheme.primary,
        },
        child: Text(
          '${index + 1}',
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
      title: Text(
        order.customerName,
        style: order.isPending ? null : const TextStyle(color: Colors.black54),
      ),
      subtitle: Text(
        [
          order.address,
          if (statusText != null) statusText,
          if (order.dueBy != null && order.isPending)
            'Hẹn trước ${formatTime(order.dueBy!)}',
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: late
          ? Tooltip(
              message: 'Dự kiến tới sau giờ hẹn',
              child: Icon(Icons.warning_amber, color: theme.colorScheme.error),
            )
          : order.codAmount > 0 && order.isPending
          ? Text(
              formatMoney(order.codAmount),
              style: theme.textTheme.labelMedium,
            )
          : null,
    );
  }
}
