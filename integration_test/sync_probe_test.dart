import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sync_probe.dart';

/// Plan Z6b, step 0, on a phone: the same scripted game as
/// test/sync/sync_probe_test.dart, with the map from the app bundle.
///
/// The fingerprints go to build/integration_response_data.json under `sync`:
///
///   flutter drive -d DEVICE --driver=test_driver/integration_test.dart \
///     --target=integration_test/sync_probe_test.dart --dart-define=SYNC_SECONDS=600
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const seconds = int.fromEnvironment('SYNC_SECONDS', defaultValue: 600);

  testWidgets('scripted game fingerprints', timeout: const Timeout(Duration(minutes: 40)), (tester) async {
    final raw = (await rootBundle.load('assets/map/world.bin')).buffer.asUint8List();
    final world = WorldData.parse(Uint8List.fromList(gzip.decode(raw)));
    final probe = SyncProbe(world, CollisionMap.fromBarriers(world.barriers));
    final prints = probe.run(
      seconds,
      onSecond: (s, fp) {
        if (s % 60 == 0) debugPrint('sync $s ${fp.toRadixString(16).padLeft(8, '0')}');
      },
    );
    final detail = SyncProbe(world, CollisionMap.fromBarriers(world.barriers)).detail();
    binding.reportData = {'sync': SyncProbe.format(prints), 'detail': detail};
    expect(prints, hasLength(seconds));
  });
}
