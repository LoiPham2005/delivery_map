import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/format.dart';
import '../models/order.dart';
import '../providers/delivery_notifier.dart';

class OrderDetailSheet extends ConsumerWidget {
  const OrderDetailSheet({
    required this.orderId,
    required this.onDeliver,
    super.key,
  });

  final String orderId;
  final VoidCallback onDeliver;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = ref.watch(deliveryProvider);
    final o = d.orders.firstWhere((e) => e.id == orderId);
    final theme = Theme.of(context);
    final proof = o.proof;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    o.customerName,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                Chip(label: Text(o.code)),
              ],
            ),
            _Line(Icons.place_outlined, o.address),
            _Line(
              Icons.payments_outlined,
              o.codAmount > 0
                  ? 'Thu hộ ${formatMoney(o.codAmount)}'
                  : 'Đã thanh toán trước',
            ),
            if (o.dueBy != null)
              _Line(Icons.alarm, 'Hẹn giao trước ${formatTime(o.dueBy!)}'),
            if (o.note != null) _Line(Icons.sticky_note_2_outlined, o.note!),
            if (proof != null) ...[
              const Divider(height: 24),
              Text(
                o.status == OrderStatus.delivered
                    ? 'Đã giao lúc ${formatTime(proof.at)}'
                    : 'Không giao được: ${proof.failReason!.label}',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (proof.photoPath != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        File(proof.photoPath!),
                        width: 96,
                        height: 96,
                        fit: BoxFit.cover,
                      ),
                    ),
                  const SizedBox(width: 12),
                  if (proof.signature != null)
                    Container(
                      height: 96,
                      width: 160,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.black12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Image.memory(proof.signature!),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        launchUrl(Uri(scheme: 'tel', path: o.phone)),
                    icon: const Icon(Icons.call),
                    label: const Text('Gọi khách'),
                  ),
                ),
                if (o.isPending && d.phase == TripPhase.running) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onDeliver,
                      icon: const Icon(Icons.inventory_2_outlined),
                      label: const Text('Giao đơn này'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Row(
      children: [
        Icon(icon, size: 18, color: Colors.black54),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ],
    ),
  );
}
