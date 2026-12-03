import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import 'features/delivery/delivery_map_page.dart';

void main() => runApp(const ProviderScope(child: DeliveryMapApp()));

class DeliveryMapApp extends StatelessWidget {
  const DeliveryMapApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Delivery Map',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorSchemeSeed: const Color(0xFF1565C0),
      useMaterial3: true,
    ),
    home: const DeliveryMapPage(),
  );
}
