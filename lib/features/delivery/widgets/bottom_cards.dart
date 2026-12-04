import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/format.dart';
import '../../../core/geo.dart' show formatDuration, formatKm;
import '../../../design/app_theme.dart';
import '../models/order.dart';
import '../models/place.dart';
import '../order_detail_page.dart';
import '../providers/delivery_notifier.dart';
import '../providers/navigation_notifier.dart';

/// Khung thẻ trắng nổi ở đáy màn, chừa chỗ cho thanh điều hướng hệ thống.
///
/// Có [peek] thì thẻ thu gọn được: vuốt xuống (hoặc chạm thanh kéo) → chỉ còn
/// [peek] một dòng cho đỡ che bản đồ; vuốt lên → mở lại đầy đủ [child].
class BottomCard extends StatefulWidget {
  const BottomCard({required this.child, this.peek, super.key});
  final Widget child;
  final Widget? peek;

  @override
  State<BottomCard> createState() => _BottomCardState();
}

class _BottomCardState extends State<BottomCard>
    with SingleTickerProviderStateMixin {
  /// 0 = mở hết, 1 = thu gọn. Kéo tay thì đổi trực tiếp theo ngón tay.
  // Tạo ngay trong initState. Để `late` (tạo lười) thì thẻ không thu gọn được
  // (thanh dẫn đường dưới) lần đầu chạm tới _t là lúc dispose → tạo AnimationController
  // trên widget đã gỡ → văng lỗi, đứng app khi tới nơi.
  late final AnimationController _t;
  double? _fullH, _peekH;

  @override
  void initState() {
    super.initState();
    _t = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  double get _range => ((_fullH ?? 0) - (_peekH ?? 0)).clamp(1, 2000);

  void _settle(double target) => _t.animateTo(
    target,
    duration: const Duration(milliseconds: 240),
    curve: Curves.easeOutCubic,
  );

  void _onDragEnd(DragEndDetails e) {
    final v = e.primaryVelocity ?? 0;
    if (v.abs() > 400) {
      _settle(v > 0 ? 1 : 0); // vuốt nhanh → theo hướng vuốt
    } else {
      _settle(_t.value > 0.5 ? 1 : 0); // thả chậm → về phía gần hơn
    }
  }

  void _measuredFull(Size s) {
    if (s.height != _fullH) setState(() => _fullH = s.height);
  }

  void _measuredPeek(Size s) {
    if (s.height != _peekH) setState(() => _peekH = s.height);
  }

  @override
  Widget build(BuildContext context) {
    final peek = widget.peek;
    final canCollapse = peek != null;

    Widget body = widget.child;
    if (canCollapse) {
      final full = _MeasureSize(onSize: _measuredFull, child: widget.child);
      final small = _MeasureSize(onSize: _measuredPeek, child: peek);
      body = (_fullH == null || _peekH == null)
          // Lần đầu: đo chiều cao 2 dạng (dạng gọn đo ngầm, không hiện).
          ? Stack(
              children: [
                full,
                Offstage(child: small),
              ],
            )
          : AnimatedBuilder(
              animation: _t,
              builder: (context, _) {
                final t = _t.value;
                return SizedBox(
                  height: _fullH! + (_peekH! - _fullH!) * t,
                  child: ClipRect(
                    child: Stack(
                      children: [
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: IgnorePointer(
                            ignoring: t > 0.5,
                            child: Opacity(opacity: 1 - t, child: full),
                          ),
                        ),
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: IgnorePointer(
                            ignoring: t <= 0.5,
                            child: Opacity(opacity: t, child: small),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
    }

    final card = Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        16,
        canCollapse ? 0 : 16,
        16,
        12 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (canCollapse)
            // Thanh kéo: chạm để thu / mở.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _settle(_t.value > 0.5 ? 0 : 1),
              child: SizedBox(
                height: 22,
                child: Center(
                  child: Container(
                    width: 38,
                    height: 4.5,
                    decoration: BoxDecoration(
                      color: AppColors.line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),
          body,
        ],
      ),
    );

    return (canCollapse
            ? GestureDetector(
                onVerticalDragStart: (_) => _t.stop(),
                // Kéo xuống bao nhiêu px thì thẻ thấp đi bấy nhiêu px — bám tay.
                onVerticalDragUpdate: (e) =>
                    _t.value = (_t.value + e.delta.dy / _range).clamp(0.0, 1.0),
                onVerticalDragEnd: _onDragEnd,
                child: card,
              )
            : card)
        .animate()
        .slideY(begin: 0.25, duration: 280.ms, curve: Curves.easeOutCubic)
        .fadeIn(duration: 200.ms);
  }
}

/// Báo kích thước con sau mỗi lần layout (để biết chiều cao thật của 2 dạng thẻ).
class _MeasureSize extends SingleChildRenderObjectWidget {
  const _MeasureSize({required this.onSize, required super.child});
  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureSize(onSize);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasureSize r) =>
      r.onSize = onSize;
}

class _RenderMeasureSize extends RenderProxyBox {
  _RenderMeasureSize(this.onSize);
  ValueChanged<Size> onSize;
  Size? _last;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _last) return;
    _last = size;
    final s = size;
    WidgetsBinding.instance.addPostFrameCallback((_) => onSize(s));
  }
}

/// Theme cho nút rộng hết cỡ (Size.fromHeight) → đặt trong Row sẽ lỗi; nút ở dòng gọn
/// phải tự co theo chữ.
final _peekButton = FilledButton.styleFrom(
  minimumSize: const Size(0, 40),
  padding: const EdgeInsets.symmetric(horizontal: 14),
);

/// Dòng gọn khi thẻ thu nhỏ: số thứ tự · tên + dòng phụ · 1 nút chính.
class _PeekRow extends StatelessWidget {
  const _PeekRow({
    required this.badge,
    required this.title,
    required this.subtitle,
    this.action,
  });

  final Widget badge;
  final String title;
  final Widget subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Row(
      children: [
        badge,
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: text.titleSmall,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              DefaultTextStyle.merge(
                style: text.bodySmall?.copyWith(color: AppColors.muted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                child: subtitle,
              ),
            ],
          ),
        ),
        if (action != null) ...[const SizedBox(width: 10), action!],
      ],
    );
  }
}

/// Mặc định: đơn kế tiếp + một nút "Chỉ đường".
class NextStopCard extends ConsumerWidget {
  const NextStopCard({
    required this.onGo,
    required this.onShowList,
    required this.onShowSummary,
    super.key,
  });

  final void Function(Order order) onGo;
  final VoidCallback onShowList;
  final VoidCallback onShowSummary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(deliveryProvider);
    final text = Theme.of(context).textTheme;
    final next = d.nextStop;
    final done = d.orders.length - d.pendingCount;

    if (next == null) {
      return BottomCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.celebration_rounded,
              color: AppColors.accent,
              size: 40,
            ),
            const SizedBox(height: 8),
            Text('Xong hết đơn hôm nay!', style: text.titleMedium),
            const SizedBox(height: 4),
            Text(
              '${d.deliveredCount} giao thành công · đã thu ${formatMoney(d.codCollected)}',
              style: text.bodySmall?.copyWith(color: AppColors.muted),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: onShowSummary,
              child: const Text('Xem báo cáo cuối ngày'),
            ),
          ],
        ),
      );
    }

    final index = d.stops.indexOf(next);
    return BottomCard(
      peek: _PeekRow(
        badge: _NumberBadge(index + 1, color: AppColors.accent),
        title: next.customerName,
        subtitle: Text(next.address),
        action: FilledButton.icon(
          onPressed: () => onGo(next),
          style: _peekButton,
          icon: const Icon(Icons.directions_rounded, size: 18),
          label: const Text('Chỉ đường'),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                'ĐƠN TIẾP THEO',
                style: text.labelMedium?.copyWith(
                  color: AppColors.muted,
                  letterSpacing: 0.8,
                ),
              ),
              const Spacer(),
              Text(
                'Đã xong $done/${d.orders.length}',
                style: text.labelMedium?.copyWith(color: AppColors.muted),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: done / d.orders.length,
              minHeight: 5,
              backgroundColor: AppColors.line,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _NumberBadge(index + 1, color: AppColors.accent),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      next.customerName,
                      style: text.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      next.address,
                      style: text.bodySmall?.copyWith(color: AppColors.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: _orderChips(next)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => onGo(next),
                  icon: const Icon(Icons.directions_rounded),
                  label: const Text('Chỉ đường'),
                ),
              ),
              const SizedBox(width: 10),
              _SquareButton(
                icon: Icons.format_list_numbered_rounded,
                tooltip: 'Tất cả điểm giao',
                onTap: onShowList,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Đã chọn 1 đơn: thời gian + quãng đường dự kiến, nút "Bắt đầu" (như Google Maps).
class PlaceCard extends ConsumerWidget {
  const PlaceCard({required this.orderId, required this.onDeliver, super.key});

  /// Giữ mã đơn từ lúc tạo thẻ: khi bấm ✕, thẻ còn mờ dần vài trăm ms sau khi
  /// trạng thái đã bỏ chọn đơn — không được đọc lại `nav.orderId` (đã là null).
  final String orderId;
  final void Function(Order order) onDeliver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nav = ref.watch(navigationProvider);
    final d = ref.watch(deliveryProvider);
    final o = d.orders.where((e) => e.id == orderId).firstOrNull;
    if (o == null) return const SizedBox.shrink();
    final index = d.stops.indexOf(o);
    // Đang mờ dần sau khi đổi / bỏ chọn đơn → không lấy đường của đơn khác.
    final route = nav.orderId == orderId ? nav.route : null;
    final text = Theme.of(context).textTheme;
    final notifier = ref.read(navigationProvider.notifier);
    final color = switch (o.status) {
      OrderStatus.delivered => AppColors.success,
      OrderStatus.failed => AppColors.danger,
      OrderStatus.pending => AppColors.brand,
    };

    return BottomCard(
      peek: _PeekRow(
        badge: _NumberBadge(index + 1, color: color),
        title: o.customerName,
        subtitle: route == null
            ? Text(o.address)
            : Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: formatDuration(route.durationS),
                      style: const TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    TextSpan(text: ' · ${formatKm(route.distanceM)}'),
                  ],
                ),
              ),
        action: o.isPending
            ? FilledButton.icon(
                onPressed: route == null ? null : () => notifier.start(),
                style: _peekButton,
                icon: const Icon(Icons.navigation_rounded, size: 18),
                label: const Text('Bắt đầu'),
              )
            : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _NumberBadge(index + 1, color: color),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(o.customerName, style: text.titleMedium),
                    Text(
                      o.address,
                      style: text.bodySmall?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: notifier.close,
                style: IconButton.styleFrom(backgroundColor: AppColors.bg),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (nav.loading && nav.orderId == orderId)
            const _Skeleton()
          else if (route != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  formatDuration(route.durationS),
                  style: text.titleLarge?.copyWith(
                    color: AppColors.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '(${formatKm(route.distanceM)})',
                  style: text.titleMedium?.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: _orderChips(o)),
          const SizedBox(height: 12),
          if (o.isPending)
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: route == null ? null : () => notifier.start(),
                    icon: const Icon(Icons.navigation_rounded),
                    label: const Text('Bắt đầu'),
                  ),
                ),
                const SizedBox(width: 10),
                _SquareButton(
                  icon: Icons.call_rounded,
                  tooltip: 'Gọi khách',
                  onTap: () => launchUrl(Uri(scheme: 'tel', path: o.phone)),
                ),
                const SizedBox(width: 10),
                _SquareButton(
                  icon: Icons.inventory_2_rounded,
                  tooltip: 'Giao hàng',
                  onTap: () => onDeliver(o),
                ),
              ],
            )
          else ...[
            _StatusBanner(o),
            const SizedBox(height: 10),
            // Đơn đã xong → xem lại ảnh, chữ ký, vị trí lúc xác nhận.
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => OrderDetailPage(orderId: o.id),
                ),
              ),
              icon: const Icon(Icons.receipt_long_rounded),
              label: const Text('Xem chi tiết'),
            ),
          ],
          if (o.isPending && route != null)
            Center(
              child: TextButton.icon(
                onPressed: () => notifier.start(simulate: true),
                icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
                label: const Text('Chạy thử (mô phỏng xe chạy)'),
                style: TextButton.styleFrom(foregroundColor: AppColors.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// Thanh dưới khi đang dẫn đường: còn bao lâu, bao xa, mấy giờ tới.
class NavBottomBar extends ConsumerWidget {
  const NavBottomBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Chỉ vẽ lại khi con số hiển thị đổi (không phải mỗi lần xe nhích).
    final (remainingS, remainingM, simulating, simSpeed) = ref.watch(
      navigationProvider.select(
        (n) => (
          (n.remainingS / 15).round() * 15.0,
          (n.remainingM / 50).round() * 50.0,
          n.simulating,
          n.simSpeed,
        ),
      ),
    );
    final notifier = ref.read(navigationProvider.notifier);
    final text = Theme.of(context).textTheme;
    final eta = DateTime.now().add(Duration(seconds: remainingS.round()));

    return BottomCard(
      child: Row(
        children: [
          IconButton(
            onPressed: notifier.close,
            iconSize: 26,
            style: IconButton.styleFrom(
              backgroundColor: AppColors.dangerSoft,
              foregroundColor: AppColors.danger,
              minimumSize: const Size(44, 44),
            ),
            icon: const Icon(Icons.close_rounded),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  formatDuration(remainingS),
                  style: text.titleLarge?.copyWith(
                    color: AppColors.success,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  '${formatKm(remainingM)} · tới lúc ${formatTime(eta)}',
                  style: text.bodySmall?.copyWith(color: AppColors.muted),
                ),
              ],
            ),
          ),
          // Tua nhanh (chỉ khi đang chạy thử): chạm để đổi 1× → 2× → 4×.
          if (simulating) ...[
            TextButton(
              onPressed: notifier.cycleSimSpeed,
              style: TextButton.styleFrom(
                backgroundColor: simSpeed > 1
                    ? AppColors.accent
                    : AppColors.accentSoft,
                foregroundColor: simSpeed > 1 ? Colors.white : AppColors.accent,
                minimumSize: const Size(52, 44),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.fast_forward_rounded, size: 18),
                  const SizedBox(width: 2),
                  Text(
                    '$simSpeed×',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
          ],
          IconButton(
            onPressed: notifier.toggleSimulation,
            tooltip: 'Mô phỏng xe chạy',
            iconSize: 26,
            style: IconButton.styleFrom(
              backgroundColor: simulating ? AppColors.brandSoft : AppColors.bg,
              foregroundColor: simulating ? AppColors.brand : AppColors.muted,
              minimumSize: const Size(44, 44),
            ),
            icon: Icon(
              simulating ? Icons.pause_rounded : Icons.play_arrow_rounded,
            ),
          ),
        ],
      ),
    );
  }
}

/// Tới nơi: hiện nút giao hàng to.
class ArrivedCard extends ConsumerWidget {
  const ArrivedCard({
    required this.orderId,
    required this.onDeliver,
    super.key,
  });

  final String orderId;
  final void Function(Order order) onDeliver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final o = ref
        .watch(deliveryProvider)
        .orders
        .where((e) => e.id == orderId)
        .firstOrNull;
    if (o == null) return const SizedBox.shrink();
    final text = Theme.of(context).textTheme;

    return BottomCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.successSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.where_to_vote_rounded,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Bạn đã tới nơi', style: text.titleMedium),
                    Text(
                      o.customerName,
                      style: text.bodySmall?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: ref.read(navigationProvider.notifier).close,
                style: IconButton.styleFrom(backgroundColor: AppColors.bg),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: _orderChips(o)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => onDeliver(o),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.success,
                  ),
                  icon: const Icon(Icons.inventory_2_rounded),
                  label: const Text('Giao hàng'),
                ),
              ),
              const SizedBox(width: 10),
              _SquareButton(
                icon: Icons.call_rounded,
                tooltip: 'Gọi khách',
                onTap: () => launchUrl(Uri(scheme: 'tel', path: o.phone)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------- Mảnh nhỏ dùng chung ----------------

List<Widget> _orderChips(Order o) => [
  if (o.codAmount > 0)
    InfoChip(
      icon: Icons.payments_rounded,
      label: 'Thu ${formatMoney(o.codAmount)}',
      color: AppColors.accent,
    )
  else
    const InfoChip(
      icon: Icons.verified_rounded,
      label: 'Đã thanh toán',
      color: AppColors.success,
    ),
  if (o.dueBy != null && o.isPending)
    InfoChip(
      icon: Icons.alarm_rounded,
      label: 'Trước ${formatTime(o.dueBy!)}',
      color: AppColors.danger,
    ),
  if (o.note != null)
    InfoChip(
      icon: Icons.sticky_note_2_rounded,
      label: o.note!,
      color: AppColors.brand,
    ),
];

class InfoChip extends StatelessWidget {
  const InfoChip({
    required this.icon,
    required this.label,
    required this.color,
    super.key,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: color),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.w600,
            fontSize: 11.5,
          ),
        ),
      ],
    ),
  );
}

class _NumberBadge extends StatelessWidget {
  const _NumberBadge(this.n, {required this.color});
  final int n;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(14),
    ),
    alignment: Alignment.center,
    child: Text(
      '$n',
      style: const TextStyle(
        color: Colors.white,
        fontSize: 15,
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    tooltip: tooltip,
    style: IconButton.styleFrom(
      backgroundColor: AppColors.brandSoft,
      foregroundColor: AppColors.brand,
      minimumSize: const Size(44, 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    icon: Icon(icon, size: 20),
  );
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner(this.o);
  final Order o;

  @override
  Widget build(BuildContext context) {
    final ok = o.status == OrderStatus.delivered;
    final color = ok ? AppColors.success : AppColors.danger;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            ok ? Icons.check_circle_rounded : Icons.cancel_rounded,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              ok
                  ? 'Đã giao lúc ${formatTime(o.proof!.at)}'
                  : 'Không giao được: ${o.proof!.failReason!.label}',
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton();

  @override
  Widget build(BuildContext context) => Container(
    height: 30,
    width: 140,
    decoration: BoxDecoration(
      color: AppColors.bg,
      borderRadius: BorderRadius.circular(8),
    ),
  ).animate(onPlay: (c) => c.repeat()).shimmer(duration: 1200.ms);
}

/// Biểu tượng đầu thẻ của địa điểm: theo biểu tượng đã lưu, chưa lưu thì ghim đỏ.
class PlaceBadge extends StatelessWidget {
  const PlaceBadge(this.place, {super.key});
  final Place place;

  @override
  Widget build(BuildContext context) {
    final icon = place.icon;
    final color = icon?.color ?? const Color(0xFFEA4335);
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon?.icon ?? Icons.place_rounded, color: color, size: 22),
    );
  }
}

/// Đã chọn một địa điểm (không phải đơn): thời gian + quãng đường, "Đi tới đây", lưu.
class DestinationCard extends ConsumerWidget {
  const DestinationCard({required this.place, required this.onSave, super.key});

  /// Giữ địa điểm lúc tạo thẻ (như [PlaceCard]) để thẻ mờ dần không đọc nhầm đích mới.
  final Place place;
  final void Function(Place place) onSave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nav = ref.watch(navigationProvider);
    // Lấy bản mới nhất (tên vừa tra xong, vừa lưu…) nếu vẫn là chỗ này.
    final same = nav.place?.location == place.location;
    final p = same ? nav.place! : place;
    final route = same ? nav.route : null;
    final notifier = ref.read(navigationProvider.notifier);
    final text = Theme.of(context).textTheme;

    return BottomCard(
      peek: _PeekRow(
        badge: PlaceBadge(p),
        title: p.name,
        subtitle: route == null
            ? Text(p.address ?? '')
            : Text(
                '${formatDuration(route.durationS)} · ${formatKm(route.distanceM)}',
              ),
        action: FilledButton.icon(
          onPressed: route == null ? null : () => notifier.start(),
          style: _peekButton,
          icon: const Icon(Icons.navigation_rounded, size: 18),
          label: const Text('Đi'),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PlaceBadge(p),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.name, style: text.titleMedium),
                    if ((p.address ?? '').isNotEmpty)
                      Text(
                        p.address!,
                        style: text.bodySmall?.copyWith(color: AppColors.muted),
                      ),
                  ],
                ),
              ),
              IconButton(
                onPressed: notifier.close,
                style: IconButton.styleFrom(backgroundColor: AppColors.bg),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (nav.loading && same)
            const _Skeleton()
          else if (route != null)
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  formatDuration(route.durationS),
                  style: text.titleLarge?.copyWith(
                    color: AppColors.success,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '(${formatKm(route.distanceM)})',
                  style: text.titleMedium?.copyWith(color: AppColors.muted),
                ),
              ],
            )
          else
            Text(
              'Không tìm được đường tới đây',
              style: text.bodyMedium?.copyWith(color: AppColors.danger),
            ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: route == null ? null : () => notifier.start(),
                  icon: const Icon(Icons.navigation_rounded),
                  label: const Text('Đi tới đây'),
                ),
              ),
              const SizedBox(width: 10),
              _SquareButton(
                icon: p.isSaved
                    ? p.icon?.icon ?? Icons.bookmark_rounded
                    : Icons.bookmark_add_outlined,
                tooltip: p.isSaved ? 'Sửa địa điểm đã lưu' : 'Lưu địa điểm',
                onTap: () => onSave(p),
              ),
            ],
          ),
          if (route != null)
            Center(
              child: TextButton.icon(
                onPressed: () => notifier.start(simulate: true),
                icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
                label: const Text('Chạy thử (mô phỏng xe chạy)'),
                style: TextButton.styleFrom(foregroundColor: AppColors.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tới địa điểm (không phải đơn): không có giao hàng, chỉ báo đã tới + "Xong".
class DestinationArrivedCard extends ConsumerWidget {
  const DestinationArrivedCard({required this.place, super.key});
  final Place place;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return BottomCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  color: AppColors.successSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.flag_rounded, color: AppColors.success),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Bạn đã tới nơi', style: text.titleMedium),
                    Text(
                      place.name,
                      style: text.bodySmall?.copyWith(color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: ref.read(navigationProvider.notifier).close,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Xong'),
          ),
        ],
      ),
    );
  }
}
