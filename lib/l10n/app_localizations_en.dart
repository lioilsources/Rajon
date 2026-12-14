// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Rajón';

  @override
  String get titleKicker => 'HANSPAULKA';

  @override
  String get titleTagline => 'Step out of the car, take the jobs and gather a crew. The neighbourhood remembers.';

  @override
  String get playButton => 'Play';

  @override
  String get aboutButton => 'About';

  @override
  String get aboutTitle => 'About Rajón';

  @override
  String get aboutBody => 'Map data © OpenStreetMap contributors, available under the Open Database License.';

  @override
  String get closeButton => 'Close';

  @override
  String get backButton => 'Back';

  @override
  String debugOverlay(String fps, String stepMs, String drawMs) {
    return '$fps fps · step $stepMs ms · draw $drawMs ms';
  }

  @override
  String get loadingMap => 'Loading the map…';

  @override
  String get mapTitle => 'Map';

  @override
  String get mapButton => 'Map';

  @override
  String get osmAttribution => '© OpenStreetMap contributors';

  @override
  String get debugFly => 'Fly';

  @override
  String debugMap(int tiles, int buildings) {
    return '$tiles tiles · $buildings buildings';
  }
}
