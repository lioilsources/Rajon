import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ol1n_liveops/ol1n_liveops.dart';
import 'package:ol1n_telemetry/testing.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/game/measure.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final dictionary = measureDictionary('1.0.0');

  test('docs/telemetry.md lists exactly what the game may send', () {
    expect(telemetryDocProblems(dictionary, File('docs/telemetry.md').readAsStringSync()), isEmpty);
  });

  test('nothing sent is free text', () => expect(telemetryDictionaryProblems(dictionary), isEmpty));

  test('without a key nothing goes out', () async => expect(await telemetryNoKeyProblems(dictionary), isEmpty));

  test('switched off means nothing', () async => expect(await telemetryOffProblems(dictionary), isEmpty));

  test('a finished job counts as the main action, a failed one does not', () async {
    final sent = <String>[];
    await Ol1nLiveOps.init(
      LiveOpsConfig(app: 'rajon', appVersion: '1.0.0', store: MemoryLiveOpsStore(), meter: (e, _) => sent.add(e)),
      observeLifecycle: false,
    );
    Measure.onEvents(const [SimEvent(SimEventKind.jobFailed), SimEvent(SimEventKind.districtWon)]);
    expect(sent, isEmpty);
    Measure.onEvents(const [SimEvent(SimEventKind.jobDone)]);
    expect(sent, ['core_action']);
  });
}
