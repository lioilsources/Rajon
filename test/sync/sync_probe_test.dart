import 'dart:io';
import 'dart:typed_data';

import 'package:rajon/core/map/collision_map.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/sync_probe.dart';
import 'package:test/test.dart';

/// Plan Z6b, step 0: the scripted game on the host VM.
///
/// By default a short run that checks the probe repeats itself. CI sets
/// SYNC_SECONDS=600 and SYNC_OUT=<file> on each desktop runner and compares
/// the files with those from the iOS and Android runs (`.github/workflows/sync.yml`).
void main() {
  final seconds = int.tryParse(Platform.environment['SYNC_SECONDS'] ?? '') ?? 20;
  final out = Platform.environment['SYNC_OUT'];

  SyncProbe probe() {
    final world = WorldData.parse(Uint8List.fromList(gzip.decode(File('assets/map/world.bin').readAsBytesSync())));
    return SyncProbe(world, CollisionMap.fromBarriers(world.barriers));
  }

  test('scripted game gives the same fingerprints twice', () {
    final a = probe().run(seconds);
    if (out != null) {
      File(out)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync('${SyncProbe.format(a)}\n');
      File(out.replaceAll(RegExp(r'\.txt$'), '.detail')).writeAsStringSync('${probe().detail()}\n');
      return;
    }
    expect(probe().run(seconds), a);
    expect(a.toSet().length, a.length, reason: 'state must change every second');
  }, timeout: const Timeout(Duration(minutes: 30)));
}
