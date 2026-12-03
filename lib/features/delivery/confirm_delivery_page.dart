import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:signature/signature.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/format.dart';
import '../../core/geo.dart';
import '../../design/app_theme.dart';
import '../../shared/top_toast.dart';
import 'models/order.dart';
import 'providers/delivery_notifier.dart';
import 'providers/navigation_notifier.dart';

/// Xác nhận giao (POD): ảnh hàng + chữ ký khách, hoặc báo không giao được kèm lý do.
class ConfirmDeliveryPage extends HookConsumerWidget {
  const ConfirmDeliveryPage({required this.orderId, super.key});
  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final order = ref.watch(
      deliveryProvider.select(
        (s) => s.orders.firstWhere((o) => o.id == orderId),
      ),
    );
    final position = ref.read(navigationProvider.notifier).currentPosition;
    final photo = useState<XFile?>(null);
    final signature = useMemoized(
      () => SignatureController(
        penStrokeWidth: 3,
        penColor: AppColors.ink,
        exportBackgroundColor: Colors.white,
      ),
    );
    useEffect(() => signature.dispose, [signature]);
    final hasSignature = useListenableSelector(
      signature,
      () => signature.isNotEmpty,
    );
    final text = Theme.of(context).textTheme;

    // Xác nhận xa địa chỉ → cảnh báo (vẫn cho xác nhận, vị trí được lưu để đối soát).
    final distance = position == null
        ? null
        : metersBetween(position, order.location);
    final farAway = distance != null && distance > 200;

    Future<void> takePhoto() async {
      final picker = ImagePicker();
      XFile? file;
      try {
        file = await picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1280,
          imageQuality: 70,
        );
      } on PlatformException {
        // Máy ảo không có camera → chọn từ thư viện.
        file = await picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1280,
          imageQuality: 70,
        );
      }
      if (file != null) photo.value = file;
    }

    void done(String message, {bool ok = true}) {
      Navigator.of(context).pop();
      showTopToast(
        context,
        message,
        icon: ok ? Icons.check_circle_rounded : Icons.error_rounded,
        color: ok ? AppColors.success : AppColors.danger,
      );
    }

    Future<void> confirm() async {
      final png = await signature.toPngBytes();
      if (png == null) return;
      HapticFeedback.mediumImpact();
      ref
          .read(deliveryProvider.notifier)
          .confirmDelivered(
            order.id,
            photoPath: photo.value?.path,
            signature: png,
            at: position,
          );
      done('Đã giao ${order.code}');
    }

    Future<void> fail() async {
      final reason = await showModalBottomSheet<FailReason>(
        context: context,
        builder: (context) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    'Vì sao không giao được?',
                    style: text.titleMedium,
                  ),
                ),
                for (final r in FailReason.values)
                  ListTile(
                    leading: Icon(_failIcon(r), color: AppColors.danger),
                    title: Text(r.label),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    onTap: () => Navigator.of(context).pop(r),
                  ),
              ],
            ),
          ),
        ),
      );
      if (reason == null) return;
      ref
          .read(deliveryProvider.notifier)
          .markFailed(order.id, reason, at: position);
      done('${order.code}: ${reason.label}', ok: false);
    }

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            const Text('Giao hàng'),
            Text(order.code, style: text.bodySmall),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _Card(
            child: Column(
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: AppColors.brandSoft,
                      child: Text(
                        order.customerName.split(' ').last[0],
                        style: const TextStyle(
                          color: AppColors.brand,
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(order.customerName, style: text.titleMedium),
                          Text(order.address, style: text.bodySmall),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      onPressed: () =>
                          launchUrl(Uri(scheme: 'tel', path: order.phone)),
                      icon: const Icon(Icons.call_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: order.codAmount > 0
                        ? AppColors.accentSoft
                        : AppColors.successSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: order.codAmount > 0
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Cần thu của khách',
                              style: text.bodySmall?.copyWith(
                                color: AppColors.body,
                              ),
                            ),
                            Text(
                              formatMoney(order.codAmount),
                              style: text.headlineSmall?.copyWith(
                                color: const Color(0xFFE5600A),
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            const Icon(
                              Icons.verified_rounded,
                              color: AppColors.success,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Đã thanh toán — không thu tiền',
                              style: text.titleSmall?.copyWith(
                                color: AppColors.success,
                              ),
                            ),
                          ],
                        ),
                ),
                if (order.note != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      const Icon(
                        Icons.sticky_note_2_rounded,
                        size: 18,
                        color: AppColors.muted,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(order.note!, style: text.bodyMedium),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          if (farAway)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.wrong_location_rounded,
                    color: AppColors.danger,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Bạn đang cách địa chỉ ${formatKm(distance)}. Vị trí lúc xác nhận sẽ được lưu để đối soát.',
                      style: const TextStyle(
                        color: AppColors.danger,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          _Card(
            title: '1. Ảnh hàng đã giao',
            child: InkWell(
              onTap: takePhoto,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                height: 150,
                decoration: BoxDecoration(
                  color: AppColors.bg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.line, width: 1.5),
                ),
                clipBehavior: Clip.antiAlias,
                alignment: Alignment.center,
                child: photo.value == null
                    ? const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.add_a_photo_rounded,
                            size: 32,
                            color: AppColors.brand,
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Chạm để chụp',
                            style: TextStyle(color: AppColors.brand),
                          ),
                        ],
                      )
                    : Image.file(
                        File(photo.value!.path),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: double.infinity,
                      ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          _Card(
            title: '2. Chữ ký người nhận',
            action: TextButton(
              onPressed: signature.clear,
              child: const Text('Ký lại'),
            ),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.line, width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(
                children: [
                  if (!hasSignature)
                    const Positioned.fill(
                      child: Center(
                        child: Text(
                          'Khách ký vào đây',
                          style: TextStyle(color: AppColors.line, fontSize: 20),
                        ),
                      ),
                    ),
                  Signature(
                    controller: signature,
                    height: 170,
                    backgroundColor: Colors.transparent,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          12 + MediaQuery.viewPaddingOf(context).bottom,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: AppShadows.card,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.success),
              onPressed: hasSignature ? confirm : null,
              icon: Icon(
                hasSignature ? Icons.check_rounded : Icons.draw_rounded,
              ),
              label: Text(
                hasSignature ? 'Xác nhận đã giao' : 'Chờ khách ký tên',
              ),
            ),
            const SizedBox(height: 4),
            TextButton.icon(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.danger,
                minimumSize: const Size.fromHeight(44),
              ),
              onPressed: fail,
              icon: const Icon(Icons.report_gmailerrorred_rounded, size: 20),
              label: const Text('Không giao được'),
            ),
          ],
        ),
      ),
    );
  }

  static IconData _failIcon(FailReason r) => switch (r) {
    FailReason.noAnswer => Icons.phone_missed_rounded,
    FailReason.wrongAddress => Icons.wrong_location_rounded,
    FailReason.rescheduled => Icons.event_repeat_rounded,
    FailReason.refused => Icons.block_rounded,
  };
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.title, this.action});
  final Widget child;
  final String? title;
  final Widget? action;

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
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title!,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                ?action,
              ],
            ),
          ),
        child,
      ],
    ),
  );
}
