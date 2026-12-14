import 'dart:math' as math;
import 'dart:typed_data';

import 'balance.dart';
import 'intent.dart';
import 'map/collision_map.dart';
import 'rng.dart';
import 'vec2.dart';

/// One player's state. Players are a list (length one for now) so multiplayer
/// can be added without a global "the player".
class PlayerState {
  PlayerState({required this.pos, this.heading = 0});

  Vec2 pos;

  /// Radians, 0 = north, clockwise positive.
  double heading;
}

/// The whole game simulation. Pure Dart, deterministic, fixed step.
///
/// Rendering only reads it. Same seed + same intents = same [fingerprint].
class Sim {
  Sim({int seed = Balance.defaultWorldSeed, CollisionMap? collision, Vec2 spawn = Vec2.zero})
    : worldSeed = seed,
      rng = Rng(seed),
      collision = collision ?? CollisionMap.empty(),
      players = [PlayerState(pos: spawn)];

  final int worldSeed;

  /// Static map geometry; empty in tests that need no map.
  final CollisionMap collision;
  final Rng rng;
  final List<PlayerState> players;

  /// Steps run so far.
  int tick = 0;

  double get time => tick * Balance.tickDt;

  /// Advances exactly one fixed step. [intents] has one entry per player.
  void step(List<PlayerIntent> intents) {
    assert(intents.length == players.length);
    for (var i = 0; i < players.length; i++) {
      _movePlayer(players[i], intents[i]);
    }
    tick++;
  }

  void _movePlayer(PlayerState p, PlayerIntent intent) {
    final move = intent.move.clampedToUnit();
    if (move.length == 0) return;
    final target = p.pos + move * (Balance.walkSpeed * Balance.tickDt);
    p.pos = collision.move(p.pos, target, Balance.personRadius);
    p.heading = _headingOf(move);
  }

  /// atan2 with north = 0 and clockwise positive.
  static double _headingOf(Vec2 d) => math.atan2(d.x, -d.y);

  /// Stable hash of the full simulation state, for determinism tests and save checks.
  int fingerprint() {
    final h = _Fnv32();
    h.addInt(worldSeed);
    h.addInt(tick);
    h.addInt(rng.state);
    for (final p in players) {
      h.addDouble(p.pos.x);
      h.addDouble(p.pos.y);
      h.addDouble(p.heading);
    }
    return h.value;
  }

  /// Versioned, JSON-ready snapshot of the state.
  Map<String, Object> toJson() => {
    'v': 1,
    'seed': worldSeed,
    'tick': tick,
    'rng': rng.state,
    'players': [
      for (final p in players) {'x': p.pos.x, 'y': p.pos.y, 'h': p.heading},
    ],
  };

  /// Restores a snapshot made by [toJson].
  static Sim fromJson(Map<String, Object?> json, {CollisionMap? collision}) {
    if (json['v'] != 1) {
      throw FormatException('unsupported save version ${json['v']}');
    }
    final sim = Sim(seed: json['seed']! as int, collision: collision)
      ..tick = json['tick']! as int
      ..rng.state = json['rng']! as int;
    final saved = (json['players']! as List).cast<Map<String, Object?>>();
    sim.players
      ..clear()
      ..addAll([
        for (final p in saved)
          PlayerState(
            pos: Vec2((p['x']! as num).toDouble(), (p['y']! as num).toDouble()),
            heading: (p['h']! as num).toDouble(),
          ),
      ]);
    return sim;
  }
}

/// FNV-1a over the raw bytes of the state.
class _Fnv32 {
  int value = 0x811C9DC5;
  final ByteData _buf = ByteData(8);

  void _bytes(int count) {
    for (var i = 0; i < count; i++) {
      value ^= _buf.getUint8(i);
      value = (value * 0x01000193) & 0xFFFFFFFF;
    }
  }

  void addInt(int v) {
    _buf.setInt64(0, v);
    _bytes(8);
  }

  void addDouble(double v) {
    _buf.setFloat64(0, v);
    _bytes(8);
  }
}
