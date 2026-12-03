import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:signature/signature.dart';

import '../../core/format.dart';
import '../../core/geo.dart';
import 'models/order.dart';
import 'providers/delivery_notifier.dart';
import 'providers/tracking_notifier.dart';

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
    final position = ref.read(trackingProvider).position;
    final photo = useState<XFile?>(null);
    final signature = useMemoized(
      () => SignatureController(
        penStrokeWidth: 3,
        penColor: Colors.black,
        exportBackgroundColor: Colors.white,
      ),
    );
    useEffect(() => signature.dispose, [signature]);
    final hasSignature = useListenableSelector(
      signature,
      () => signature.isNotEmpty,
    );
    final theme = Theme.of(context);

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

    void done(String message) {
      ref.read(trackingProvider.notifier).leaveStop();
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }

    Future<void> confirm() async {
      final png = await signature.toPngBytes();
      if (png == null) return;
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
        showDragHandle: true,
        builder: (context) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('Lý do không giao được'),
              ),
              for (final r in FailReason.values)
                ListTile(
                  title: Text(r.label),
                  onTap: () => Navigator.of(context).pop(r),
                ),
            ],
          ),
        ),
      );
      if (reason == null) return;
      ref
          .read(deliveryProvider.notifier)
          .markFailed(order.id, reason, at: position);
      done('${order.code}: ${reason.label}');
    }

    return Scaffold(
      appBar: AppBar(title: Text('Giao ${order.code}')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(order.customerName, style: theme.textTheme.titleLarge),
                  const SizedBox(height: 4),
                  Text(order.address),
                  if (order.note != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Ghi chú: ${order.note}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    order.codAmount > 0
                        ? 'Thu hộ: ${formatMoney(order.codAmount)}'
                        : 'Đã thanh toán — không thu tiền',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: order.codAmount > 0
                          ? const Color(0xFFE65100)
                          : const Color(0xFF2E7D32),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (farAway)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Bạn đang cách địa chỉ giao ${formatKm(distance)}. '
                'Vị trí xác nhận sẽ được lưu lại để đối soát.',
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          const SizedBox(height: 16),
          Text('Ảnh hàng đã giao', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          InkWell(
            onTap: takePhoto,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 160,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              clipBehavior: Clip.antiAlias,
              alignment: Alignment.center,
              child: photo.value == null
                  ? const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.photo_camera_outlined, size: 36),
                        SizedBox(height: 6),
                        Text('Chạm để chụp'),
                      ],
                    )
                  : Image.file(
                      File(photo.value!.path),
                      fit: BoxFit.cover,
                      width: double.infinity,
                    ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Chữ ký người nhận',
                  style: theme.textTheme.titleSmall,
                ),
              ),
              TextButton(
                onPressed: signature.clear,
                child: const Text('Ký lại'),
              ),
            ],
          ),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Colors.black26),
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: Signature(
              controller: signature,
              height: 180,
              backgroundColor: Colors.white,
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                  ),
                  onPressed: fail,
                  child: const Text('Không giao được'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: hasSignature ? confirm : null,
                  child: Text(hasSignature ? 'Xác nhận đã giao' : 'Cần chữ ký'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
