import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'app_name.dart';
import 'pages/home_page.dart';
import 'theme.dart';

void main() {
  runApp(const ProviderScope(child: CleanDictionaryApp()));
}

class CleanDictionaryApp extends StatelessWidget {
  const CleanDictionaryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return PrismApp(
      title: kAppName,
      theme: lightTheme(),
      darkTheme: darkTheme(),
      themeMode: ThemeMode.system,
      liquidGlass: LiquidGlassQuality.standard,
      locale: const Locale('zh', 'CN'),
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
      localizationsDelegates: const [
        ZhUiLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      builder: (context, child) {
        final size = MediaQuery.sizeOf(context);
        return ViewScope(size: size, isMobile: size.width < 600, child: child!);
      },
      home: const HomePage(),
    );
  }
}
