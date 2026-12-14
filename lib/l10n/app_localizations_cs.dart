// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Czech (`cs`).
class AppLocalizationsCs extends AppLocalizations {
  AppLocalizationsCs([String locale = 'cs']) : super(locale);

  @override
  String get appTitle => 'Rajón';

  @override
  String get titleKicker => 'HANSPAULKA';

  @override
  String get titleTagline => 'Vystup z auta, ber zakázky a naber partu. Čtvrť si to pamatuje.';

  @override
  String get playButton => 'Hrát';

  @override
  String get aboutButton => 'O hře';

  @override
  String get aboutTitle => 'O hře Rajón';

  @override
  String get aboutBody => 'Mapová data © přispěvatelé OpenStreetMap, k dispozici pod licencí Open Database License.';

  @override
  String get closeButton => 'Zavřít';

  @override
  String get backButton => 'Zpět';

  @override
  String debugOverlay(String fps, String stepMs, String drawMs) {
    return '$fps fps · krok $stepMs ms · kresba $drawMs ms';
  }

  @override
  String get loadingMap => 'Načítám mapu…';

  @override
  String get mapTitle => 'Mapa';

  @override
  String get mapButton => 'Mapa';

  @override
  String get osmAttribution => '© přispěvatelé OpenStreetMap';

  @override
  String get debugFly => 'Průlet';

  @override
  String debugMap(int tiles, int buildings) {
    return '$tiles dlaždic · $buildings budov';
  }
}
