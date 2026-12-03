import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import 'core/immersive.dart';
import 'design/app_theme.dart';
import 'features/onboarding/splash_page.dart';

void main() => runApp(const ProviderScope(child: GoRouteApp()));

class GoRouteApp extends StatelessWidget {
  const GoRouteApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'GoRoute',
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    locale: const Locale('vi'),
    supportedLocales: const [Locale('vi'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    builder: (context, child) => AutoHideNavBar(child: child!),
    home: const SplashPage(),
  );
}
