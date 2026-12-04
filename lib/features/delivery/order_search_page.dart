import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../../core/format.dart';
import '../../design/app_theme.dart';
import '../../core/location.dart';
import 'models/order.dart';
import 'models/place.dart';
import 'providers/saved_places_notifier.dart';
import 'services/place_service.dart';
import 'providers/delivery_notifier.dart';

/// Tìm đơn (tên khách / địa chỉ / mã đơn / SĐT — gõ không dấu cũng ra), địa điểm đã
/// lưu, và mọi địa điểm khác (tên đường, toà nhà, địa danh…).
///
/// Trả về [Order] hoặc [Place] qua `Navigator.pop`.
class OrderSearchPage extends HookConsumerWidget {
  const OrderSearchPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final query = useState('');
    final places = useState<List<Place>>(const []);
    final searching = useState(false);
    final d = ref.watch(deliveryProvider);
    final saved = ref.watch(savedPlacesProvider);
    final raw = query.value.trim();
    final q = foldVietnamese(raw);
    final stops = d.stops;
    final orders = [
      for (var i = 0; i < stops.length; i++)
        if (q.isEmpty ||
            foldVietnamese(
              '${stops[i].customerName} ${stops[i].address} ${stops[i].code} ${stops[i].phone}',
            ).contains(q))
          (index: i + 1, order: stops[i]),
    ];
    final savedHits = [
      for (final p in saved)
        if (q.isEmpty ||
            foldVietnamese('${p.name} ${p.address ?? ''}').contains(q))
          p,
    ];

    // Gõ xong 0.6 giây mới hỏi máy chủ (dịch vụ miễn phí giới hạn ~1 lần/giây).
    useEffect(() {
      places.value = const [];
      if (raw.length < 3) {
        searching.value = false;
        return null;
      }
      searching.value = true;
      var alive = true;
      final timer = Timer(const Duration(milliseconds: 600), () async {
        final near = ref.read(myLocationProvider).position;
        final found = await ref
            .read(placeServiceProvider)
            .search(raw, near: near);
        if (!alive) return;
        places.value = found;
        searching.value = false;
      });
      return () {
        alive = false;
        timer.cancel();
      };
    }, [raw]);

    final children = <Widget>[
      if (savedHits.isNotEmpty) ...[
        const _Header('Địa điểm đã lưu'),
        for (final p in savedHits)
          _PlaceTile(
            place: p,
            leading: CircleAvatar(
              backgroundColor: p.icon?.color ?? Colors.amber,
              child: Icon(
                p.icon?.icon ?? Icons.star_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
      ],
      if (orders.isNotEmpty) ...[
        const _Header('Đơn hàng hôm nay'),
        for (final r in orders) _OrderTile(index: r.index, order: r.order),
      ],
      if (raw.length >= 3) ...[
        const _Header('Địa điểm'),
        if (searching.value)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2.5)),
          )
        else if (places.value.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Text(
              'Không tìm thấy địa điểm nào. Thử tên đường, toà nhà hoặc địa danh.',
              style: TextStyle(color: AppColors.muted),
            ),
          )
        else
          for (final p in places.value)
            _PlaceTile(
              place: p,
              leading: const CircleAvatar(
                backgroundColor: AppColors.bg,
                child: Icon(Icons.place_rounded, color: Color(0xFFEA4335)),
              ),
            ),
      ] else if (raw.isNotEmpty && orders.isEmpty && savedHits.isEmpty)
        const Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Gõ thêm để tìm địa điểm…',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted),
          ),
        ),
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
                        hintText: 'Tìm đơn, khách hoặc địa điểm…',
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
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                children: children,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
    child: Text(
      text.toUpperCase(),
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: AppColors.muted,
        letterSpacing: 0.8,
      ),
    ),
  );
}

class _PlaceTile extends StatelessWidget {
  const _PlaceTile({required this.place, required this.leading});
  final Place place;
  final Widget leading;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: () => Navigator.of(context).pop(place),
    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
    leading: leading,
    title: Text(
      place.name,
      style: const TextStyle(fontWeight: FontWeight.w600),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    subtitle: (place.address ?? '').isEmpty
        ? null
        : Text(place.address!, maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.index, required this.order});
  final int index;
  final Order order;

  @override
  Widget build(BuildContext context) {
    final o = order;
    return ListTile(
      onTap: () => Navigator.of(context).pop(o),
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: CircleAvatar(
        backgroundColor: switch (o.status) {
          OrderStatus.delivered => AppColors.successSoft,
          OrderStatus.failed => AppColors.dangerSoft,
          OrderStatus.pending => AppColors.brandSoft,
        },
        child: Text(
          '$index',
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
