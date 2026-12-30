import 'dart:typed_data';

import '../intent.dart';
import '../law/law.dart';
import '../places/jobs.dart';
import '../places/shops.dart';
import '../vec2.dart';

/// [PlayerIntent] as bytes for the network (docs/sit.md).
///
/// Sticks are rounded to fit, so the sender must play the decoded intent as well,
/// not the one it encoded: [Lockstep] does. Decoding never trusts the sender and
/// throws a [FormatException] on anything a game could not have sent.
abstract final class IntentCodec {
  static const int _move = 1 << 13, _aimPoint = 1 << 14, _aimDir = 1 << 15, _fireAt = 1 << 16;
  static const int _throttle = 1 << 17, _steer = 1 << 18, _slot = 1 << 19;
  static const int _order = 1 << 20, _job = 1 << 21, _arrest = 1 << 22;
  static const int _known = (1 << 23) - 1;

  static int _s8(double v) => (v.clamp(-1.0, 1.0) * 127).truncate();
  static int _s16(double v) => (v.clamp(-1.0, 1.0) * 32767).truncate();

  static void encode(PlayerIntent it, BytesBuilder out) {
    var f = 0;
    final held = [
      it.fire, it.interact, it.vehicle, it.jump, it.sprint, it.reload, it.nextWeapon, //
      it.prevWeapon, it.handbrake, it.mine, it.deck, it.dropCrew, it.horn,
    ];
    for (var i = 0; i < held.length; i++) {
      if (held[i]) f |= 1 << i;
    }
    final body = BytesBuilder(copy: false);
    void s8(double v) => body.addByte(_s8(v) & 0xFF);
    void s16(double v) => body.add((ByteData(2)..setInt16(0, _s16(v))).buffer.asUint8List());
    void f32(double v) => body.add((ByteData(4)..setFloat32(0, v)).buffer.asUint8List());

    if (it.move.x != 0 || it.move.y != 0) {
      f |= _move;
      s8(it.move.x);
      s8(it.move.y);
    }
    if (it.aimPoint case final p?) {
      f |= _aimPoint;
      f32(p.x);
      f32(p.y);
    }
    if (it.aimDir case final d?) {
      f |= _aimDir;
      s16(d.x);
      s16(d.y);
    }
    if (it.fireAt case final p?) {
      f |= _fireAt;
      f32(p.x);
      f32(p.y);
    }
    if (it.throttle case final v?) {
      f |= _throttle;
      s8(v);
    }
    if (it.steer case final v?) {
      f |= _steer;
      s8(v);
    }
    if (it.weaponSlot case final v?) {
      f |= _slot;
      body.addByte(v & 0xFF);
    }
    if (it.order case final o?) {
      f |= _order;
      body.addByte(o.item.index);
      body.addByte(o.arg & 0xFF);
    }
    if (it.job case final j?) {
      f |= _job;
      body.addByte(j.cancel ? 0xFF : j.take & 0x7F);
    }
    if (it.arrest case final a?) {
      f |= _arrest;
      body.addByte(a.index);
    }
    out
      ..addByte(f >> 16)
      ..addByte((f >> 8) & 0xFF)
      ..addByte(f & 0xFF)
      ..add(body.takeBytes());
  }

  /// Reads one intent at [at]; returns it with the offset after it.
  static (PlayerIntent, int) decode(ByteData d, int at) {
    var o = at;
    int take(int n) {
      if (o + n > d.lengthInBytes) throw const FormatException('short intent');
      o += n;
      return o - n;
    }

    T pick<T>(List<T> values) {
      final i = d.getUint8(take(1));
      if (i >= values.length) throw const FormatException('unknown value');
      return values[i];
    }

    double f32() {
      final v = d.getFloat32(take(4));
      if (!v.isFinite) throw const FormatException('not a number');
      return v;
    }

    double s8() => d.getInt8(take(1)).clamp(-127, 127) / 127;
    double s16() => d.getInt16(take(2)).clamp(-32767, 32767) / 32767;

    final f = d.getUint8(take(1)) << 16 | d.getUint16(take(2));
    if (f & ~_known != 0) throw const FormatException('unknown flags');
    bool has(int bit) => f & bit != 0;

    // Argument order is reading order, the same as in [encode].
    final move = has(_move) ? Vec2(s8(), s8()) : Vec2.zero;
    final aimPoint = has(_aimPoint) ? Vec2(f32(), f32()) : null;
    final aimDir = has(_aimDir) ? Vec2(s16(), s16()) : null;
    final fireAt = has(_fireAt) ? Vec2(f32(), f32()) : null;
    final throttle = has(_throttle) ? s8() : null;
    final steer = has(_steer) ? s8() : null;
    final slot = has(_slot) ? d.getUint8(take(1)) : null;
    final order = has(_order) ? ShopOrder(pick(ShopItem.values), d.getUint8(take(1))) : null;
    JobCommand? job;
    if (has(_job)) {
      final v = d.getUint8(take(1));
      job = v == 0xFF ? const JobCommand.cancel() : JobCommand.take(v);
    }
    final arrest = has(_arrest) ? pick(ArrestChoice.values) : null;
    return (
      PlayerIntent(
        move: move,
        aimPoint: aimPoint,
        aimDir: aimDir,
        fireAt: fireAt,
        fire: has(1 << 0),
        interact: has(1 << 1),
        vehicle: has(1 << 2),
        jump: has(1 << 3),
        sprint: has(1 << 4),
        reload: has(1 << 5),
        nextWeapon: has(1 << 6),
        prevWeapon: has(1 << 7),
        handbrake: has(1 << 8),
        mine: has(1 << 9),
        deck: has(1 << 10),
        dropCrew: has(1 << 11),
        horn: has(1 << 12),
        throttle: throttle,
        steer: steer,
        weaponSlot: slot,
        order: order,
        job: job,
        arrest: arrest,
      ),
      o,
    );
  }
}
