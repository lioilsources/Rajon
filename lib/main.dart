import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:ol1n_telemetry/ol1n_telemetry.dart';

import 'game/desktop_window.dart';
import 'game/gamepad/orientation.dart';
import 'game/gamepad/pad.dart';
import 'game/input_scheme.dart';
import 'game/measure.dart';
import 'game/palette.dart';
import 'game/portraits.dart';
import 'l10n/app_localizations.dart';
import 'ui/pad_navigator.dart';
import 'ui/figure_lab_screen.dart';
import 'ui/title_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Settings.load();
  await Portraits.init();
  // Desktop: fullscreen window, F11 toggles.
  await DesktopWindow.start();
  await Pad.start();
  // Portrait, or landscape with a controller (set before the first frame).
  await OrientationKeeper(Pad.reader).start();
  unawaited(Measure.start(_language));
  runApp(const RajonApp());
}

/// The game's language on this device, as [RajonApp] resolves it.
String _language() {
  for (final l in WidgetsBinding.instance.platformDispatcher.locales) {
    if (AppLocalizations.supportedLocales.any((s) => s.languageCode == l.languageCode)) return l.languageCode;
  }
  return 'en';
}

class RajonApp extends StatelessWidget {
  const RajonApp({super.key});

  /// The app's navigator, for going back with the controller's B.
  static final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (context) => AppLocalizations.of(context).appTitle,
      debugShowCheckedModeBanner: false,
      navigatorKey: navigatorKey,
      navigatorObservers: [TelemetryNavigatorObserver(screenRoutes)],
      // Screens and panels with a controller (G3).
      builder: (context, child) => PadNavigator(pad: Pad.reader, navigatorKey: navigatorKey, child: child!),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      // English for any language the game doesn't speak.
      localeListResolutionCallback: (locales, supported) {
        for (final locale in locales ?? const <Locale>[]) {
          for (final s in supported) {
            if (s.languageCode == locale.languageCode) return s;
          }
        }
        return const Locale('en');
      },
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Palette.night,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Palette.accent,
          brightness: Brightness.dark,
          primary: Palette.accent,
          onPrimary: Palette.night,
          surface: Palette.surface,
        ),
        useMaterial3: true,
      ),
      home: const bool.fromEnvironment('FIGURE_LAB') ? const FigureLabScreen() : const TitleScreen(),
    );
  }
}
