import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../core/format.dart';
import '../../design/app_theme.dart';
import 'models/order.dart';
import 'providers/delivery_notifier.dart';

/// Tìm đơn theo tên khách / địa chỉ / mã đơn / SĐT — gõ không dấu cũng ra.
class OrderSearchPage extends HookConsumerWidget {
  const OrderSearchPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = useState('');
    final d = ref.watch(deliveryProvider);
    final q = foldVietnamese(query.value.trim());
    final stops = d.stops;
    final results = [
      for (var i = 0; i < stops.length; i++)
        if (q.isEmpty ||
            foldVietnamese(
              '${stops[i].customerName} ${stops[i].address} ${stops[i].code} ${stops[i].phone}',
            ).contains(q))
          (index: i + 1, order: stops[i]),
    ];

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                  Expanded(
                    child: TextField(
                      autofocus: true,
                      onChanged: (v) => query.value = v,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Tìm đơn, khách, địa chỉ…',
                        filled: true,
                        fillColor: AppColors.bg,
                        prefixIcon: const Icon(Icons.search_rounded),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(28),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: results.isEmpty
                  ? const Center(
                      child: Text(
                        'Không tìm thấy đơn nào',
                        style: TextStyle(color: AppColors.muted),
                      ),
                    )
                  : ListView.separated(
                      itemCount: results.length,
                      separatorBuilder: (_, _) =>
                          const Divider(indent: 72, height: 1),
                      itemBuilder: (context, i) {
                        final r = results[i];
                        final o = r.order;
                        return ListTile(
                          onTap: () => Navigator.of(context).pop(o),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 4,
                          ),
                          leading: CircleAvatar(
                            backgroundColor: switch (o.status) {
                              OrderStatus.delivered => AppColors.successSoft,
                              OrderStatus.failed => AppColors.dangerSoft,
                              OrderStatus.pending => AppColors.brandSoft,
                            },
                            child: Text(
                              '${r.index}',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: switch (o.status) {
                                  OrderStatus.delivered => AppColors.success,
                                  OrderStatus.failed => AppColors.danger,
                                  OrderStatus.pending => AppColors.brand,
                                },
                              ),
                            ),
                          ),
                          title: Text(
                            o.customerName,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text('${o.code} · ${o.address}'),
                          trailing: o.codAmount > 0
                              ? Text(
                                  formatMoney(o.codAmount),
                                  style: const TextStyle(
                                    color: AppColors.accent,
                                    fontWeight: FontWeight.w600,
                                  ),
                                )
                              : null,
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bỏ dấu tiếng Việt + chữ thường, để "lang ha" tìm ra "Láng Hạ".
String foldVietnamese(String s) {
  const groups = {
    'a': 'àáạảãâầấậẩẫăằắặẳẵ',
    'e': 'èéẹẻẽêềếệểễ',
    'i': 'ìíịỉĩ',
    'o': 'òóọỏõôồốộổỗơờớợởỡ',
    'u': 'ùúụủũưừứựửữ',
    'y': 'ỳýỵỷỹ',
    'd': 'đ',
  };
  final map = <String, String>{
    for (final e in groups.entries)
      for (final ch in e.value.split('')) ch: e.key,
  };
  return s.toLowerCase().split('').map((c) => map[c] ?? c).join();
}
