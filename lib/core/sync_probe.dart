import 'balance.dart';
import 'combat/weapons.dart';
import 'intent.dart';
import 'map/collision_map.dart';
import 'map/world_data.dart';
import 'sim.dart';
import 'vec2.dart';
import 'vehicle.dart';

/// Plays the same scripted game on any platform and records a state
/// fingerprint once a simulated second (plan Z6b, step 0).
///
/// Lockstep networking needs every device to compute bit-identical states.
/// CI runs this on iOS, Android, macOS, Windows and Linux and compares the
/// lists; the first second that differs points at the system to fix.
///
/// The script itself uses no floating point maths that could differ between
/// platforms: directions come from a table of exact values.
class SyncProbe {
  SyncProbe(WorldData world, CollisionMap collision, {int seed = 20261230})
    : sim = Sim(seed: seed, collision: collision, spawn: _spawn(world, collision), world: world);

  final Sim sim;

  /// Unit directions with exactly representable components (3-4-5 triangles).
  static const List<Vec2> _dirs = [
    Vec2(1, 0),
    Vec2(0.8, 0.6),
    Vec2(0, 1),
    Vec2(-0.6, 0.8),
    Vec2(-1, 0),
    Vec2(-0.8, -0.6),
    Vec2(0, -1),
    Vec2(0.6, -0.8),
  ];

  static Vec2 _spawn(WorldData world, CollisionMap collision) =>
      nearestFree(collision, world.places['spawn'] ?? Vec2.zero, Balance.personRadius + 0.1);

  /// The intent for one tick: walks, sprints, rolls, boards and drives, shoots,
  /// reloads and switches weapons in a 40 s cycle, so every system gets used.
  static PlayerIntent intent(int tick) {
    final second = tick ~/ 60;
    final frame = tick % 60;
    final phase = second % 40;
    final dir = _dirs[(second ~/ 4 * 3 + second ~/ 7) % _dirs.length];
    final aim = _dirs[(second * 5 + 1) % _dirs.length];
    final edge = frame == 2;
    return PlayerIntent(
      move: phase % 9 == 8 ? Vec2.zero : dir,
      aimDir: aim,
      fire: phase % 5 == 0 && frame < 30,
      vehicle: edge && (phase == 10 || phase == 30),
      nextWeapon: edge && phase == 20,
      reload: edge && phase == 25,
      jump: edge && phase == 35,
      sprint: phase > 12 && phase < 18,
      handbrake: phase == 33,
    );
  }

  /// Keeps the player alive and armed so the run does not end in a hospital
  /// loop; the same on every platform, so it is part of the script.
  void _topUp() {
    final p = sim.players.first;
    if (p.hp < 60) p.hp = 200;
    for (final w in handWeapons) {
      if ((p.ammo[w] ?? 0) < 5) p.ammo[w] = 50;
    }
  }

  /// Before boarding, puts the player beside the nearest road vehicle so the
  /// run drives too; part of the script like [_topUp].
  void _stage(int second) {
    final p = sim.players.first;
    if (second % 40 != 9 || p.vehicleId != null) return;
    VehicleState? best;
    var bestD = double.infinity;
    for (final v in sim.vehicles) {
      if (v.wreck || v.spec.rail || v.kind == VehicleKind.ferry) continue;
      final dx = v.pos.x - p.pos.x, dy = v.pos.y - p.pos.y;
      final d = dx * dx + dy * dy;
      if (d < bestD) {
        best = v;
        bestD = d;
      }
    }
    if (best == null) return;
    p.pos = nearestFree(
      sim.collision,
      best.local(0, -(best.spec.width / 2 + 0.6)),
      Balance.personRadius + 0.1,
      maxDist: 3,
    );
  }

  /// Runs [seconds] simulated seconds and returns one fingerprint per second.
  List<int> run(int seconds, {void Function(int second, int fingerprint)? onSecond}) {
    final out = <int>[];
    for (var s = 0; s < seconds; s++) {
      _stage(sim.tick ~/ 60);
      for (var f = 0; f < 60; f++) {
        sim.step([intent(sim.tick)]);
      }
      _topUp();
      final fp = sim.fingerprint();
      out.add(fp);
      onSecond?.call(s + 1, fp);
    }
    return out;
  }

  /// Where a fresh probe drifts: the parts at the start, every tick of the
  /// first second, then the parts again. Run on a new probe, not after [run].
  String detail() {
    String parts() => [for (final e in sim.fingerprintParts().entries) '  ${e.key} ${_hex(e.value)}'].join('\n');
    final out = <String>['parts at tick 0', parts()];
    _stage(0);
    for (var f = 0; f < 60; f++) {
      sim.step([intent(sim.tick)]);
      out.add('tick ${sim.tick} ${_hex(sim.fingerprint())}');
    }
    out
      ..add('parts at tick 60')
      ..add(parts());
    return out.join('\n');
  }

  static String _hex(int v) => v.toRadixString(16).padLeft(8, '0');

  /// One line per second, `second fingerprint` in hex: the format CI compares.
  static String format(List<int> prints) =>
      [for (var i = 0; i < prints.length; i++) '${i + 1} ${_hex(prints[i])}'].join('\n');
}
