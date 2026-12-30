import 'dart:async';

import 'package:ol1n_liveops/ol1n_liveops.dart';
import 'package:ol1n_telemetry/ol1n_telemetry.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/sim.dart';

/// Names of the app's routes, for [TelemetryNavigatorObserver]: route name to screen.
const Map<String, String> screenRoutes = {
  '/': 'title',
  '/wardrobe': 'wardrobe',
  '/room': 'room',
  '/game': 'game',
  '/map': 'map',
  '/settings': 'settings',
};

/// Everything the game may ever send, mirrored in docs/telemetry.md (a test compares them).
TelemetryDictionary measureDictionary(String appVersion) => TelemetryDictionary(
  appVersion: appVersion,
  languages: {'cs', 'en'},
  screens: screenRoutes.values.toSet(),
  features: {'coop', 'network', 'gamepad'},
  events: {
    'game_start': {
      'mode': const EnumProp({'new', 'saved', 'network'}),
      'players': const IntProp(8),
    },
    'net_end': {
      'result': const EnumProp({'left', 'lost', 'drifted'}),
    },
    ...TelemetryDictionary.liveOps(coreActions: {'job_done'}, moments: {'job_done', 'district_won'}),
  },
);

/// Anonymous usage counts and the request for a review (docs/telemetry.md).
///
/// Without TELEMETRY_KEY and TELEMETRY_HOST in the build nothing is recorded or sent.
/// Nothing in the game reads from here.
abstract final class Measure {
  static Future<void> start(String Function() language) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final version = (await PackageInfo.fromPlatform()).version;
      final store = PrefsMeasureStore(prefs);
      // Before the first save: afterwards every install would look like an old one.
      final before = prefs.containsKey('save');
      await Telemetry.init(
        app: 'rajon',
        appVersion: version,
        dictionary: measureDictionary(version),
        store: store,
        lang: language,
        hadDataBefore: () => before,
      );
      await Ol1nLiveOps.init(LiveOpsConfig(app: 'rajon', appVersion: version, store: store, meter: Telemetry.track));
    } on Exception {
      // Measuring must never keep the game from starting.
    }
  }

  static void gameStart(String mode, int players) => Telemetry.track('game_start', {'mode': mode, 'players': players});

  static void netEnd(String result) => Telemetry.track('net_end', {'result': result});

  /// What went well in the game: a job done is its main action, and with a district
  /// won the moment to ask for a review (the package decides whether to).
  static void onEvents(Iterable<SimEvent> events) {
    for (final e in events) {
      if (e.kind == SimEventKind.jobDone) {
        Telemetry.activation();
        Ol1nLiveOps.coreAction('job_done');
        Ol1nLiveOps.review.happyMoment('job_done');
      } else if (e.kind == SimEventKind.districtWon) {
        Ol1nLiveOps.review.happyMoment('district_won');
      }
    }
  }
}

/// The few values both packages keep, in the app's preferences.
class PrefsMeasureStore implements TelemetryStore, LiveOpsStore {
  PrefsMeasureStore(this._prefs);

  final SharedPreferences _prefs;

  @override
  Future<String?> read(String key) async => _prefs.getString(key);

  @override
  Future<void> write(String key, String value) => _prefs.setString(key, value);

  @override
  Future<void> remove(String key) => _prefs.remove(key);
}
