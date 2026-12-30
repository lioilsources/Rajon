import 'dart:collection';
import 'dart:typed_data';

import '../balance.dart';
import '../intent.dart';
import '../sim.dart';
import 'intent_codec.dart';

/// Steps one [Sim] together with other devices (plan Z6b, docs/sit.md).
///
/// Every device runs the whole game and only input travels. A tick runs once the
/// input of everybody in the game for that tick is here; own input is played
/// [delay] ticks after it was pressed, which hides the way to the others.
/// Knows nothing about sockets: [send] and [sendHash] go out, [receive],
/// [playerLeft] and [checkHash] come in.
class Lockstep {
  Lockstep({
    required this.sim,
    required List<int> slots,
    required this.me,
    required this.delay,
    required this.send,
    required this.sendHash,
    this.onLeft,
    this.onDesync,
  }) : assert(slots.contains(me)),
       assert(delay > 0),
       _slots = [...slots]..sort() {
    for (final s in _slots) {
      _queues[s] = Queue();
      _received[s] = 0;
    }
    while (sim.players.length < _slots.length) {
      if (sim.join(limit: Balance.maxNetPlayers) == null) throw StateError('no room for ${_slots.length} players');
    }
    sim
      ..leashed = false
      ..events.clear();
    // The first ticks run before anybody's first press can arrive.
    for (var i = 0; i < delay; i++) {
      _press(PlayerIntent.idle);
    }
    _flush();
  }

  final Sim sim;

  /// This device's slot in the room.
  final int me;
  final int delay;

  /// A run of own ticks for the relay.
  final void Function(Uint8List frame) send;
  final void Function(int tick, int fingerprint) sendHash;

  /// Somebody's world is no longer the same as ours, first noticed at [tick].
  final void Function(int slot, int tick)? onDesync;

  /// The player at [index] of [Sim.players] is out of the game from this tick on.
  final void Function(int index, int slot)? onLeft;

  /// Slots still playing, in the order of [Sim.players].
  final List<int> _slots;
  final Map<int, Queue<PlayerIntent>> _queues = {};

  /// Per slot: ticks received so far. Every client counts from 0, like the relay.
  final Map<int, int> _received = {};

  /// Slots that left, with the first tick without them.
  final Map<int, int> _leaving = {};
  final Map<int, int> _ownHash = {};
  final Map<int, List<(int slot, int fp)>> _earlyHash = {};

  int _tick = 0;
  int _pressed = 0;
  BytesBuilder _pack = BytesBuilder();
  int _packed = 0;

  List<int> get slots => List.unmodifiable(_slots);

  /// Ticks run so far.
  int get tick => _tick;

  /// Index of this device's player in [Sim.players].
  int get myIndex => _slots.indexOf(me);

  /// Whom the next tick waits for (their slots); empty when it can run.
  List<int> get waitingFor => [
    for (final s in _slots)
      if (_queues[s]!.isEmpty && _leaving[s] != _tick) s,
  ];

  /// Runs one tick with [press] as this player's newest input. False (and [press]
  /// not taken) when somebody's input is still missing.
  bool step(PlayerIntent press) {
    if (waitingFor.isNotEmpty) return false;
    for (final s in [..._slots]) {
      if (_leaving[s] != _tick) continue;
      final index = _slots.indexOf(s);
      sim.leave(index);
      _slots.removeAt(index);
      _queues.remove(s);
      _leaving.remove(s);
      onLeft?.call(index, s);
    }
    sim.step([for (final s in _slots) _queues[s]!.removeFirst()]);
    _tick++;
    _press(press);
    if (_packed >= Balance.netTicksPerPacket) _flush();
    if (_tick % Balance.ticksPerSecond == 0) _hash();
    return true;
  }

  void _press(PlayerIntent it) {
    final one = BytesBuilder();
    IntentCodec.encode(it, one);
    final bytes = one.takeBytes();
    // Play what the others will decode, not what was pressed.
    _queues[me]!.add(IntentCodec.decode(ByteData.sublistView(bytes), 0).$1);
    _pack.add(bytes);
    _packed++;
    _pressed++;
  }

  void _flush() {
    if (_packed == 0) return;
    final head = ByteData(5)
      ..setUint32(0, _pressed - _packed)
      ..setUint8(4, _packed);
    send(
      (BytesBuilder()
            ..add(head.buffer.asUint8List())
            ..add(_pack.takeBytes()))
          .takeBytes(),
    );
    _pack = BytesBuilder();
    _packed = 0;
  }

  /// A frame from the relay: the sender's slot, then what [send] gave there.
  /// Throws a [FormatException] on a broken one.
  void receive(Uint8List frame) {
    if (frame.length < 6) throw const FormatException('short frame');
    final d = ByteData.sublistView(frame);
    final slot = d.getUint8(0), first = d.getUint32(1), count = d.getUint8(5);
    final queue = _queues[slot];
    if (queue == null || slot == me || first != _received[slot]) throw const FormatException('unexpected ticks');
    var at = 6;
    for (var i = 0; i < count; i++) {
      final (it, next) = IntentCodec.decode(d, at);
      queue.add(it);
      at = next;
    }
    if (at != frame.length) throw const FormatException('trailing bytes');
    _received[slot] = first + count;
  }

  /// The relay's word that [slot] is gone and [tick] is the first one without them.
  void playerLeft(int slot, int tick) {
    if (slot != me && _queues.containsKey(slot)) _leaving[slot] = tick;
  }

  void _hash() {
    final fp = sim.fingerprint();
    sendHash(_tick, fp);
    _ownHash[_tick] = fp;
    _ownHash.removeWhere((t, _) => t < _tick - 10 * Balance.ticksPerSecond);
    for (final (slot, theirs) in _earlyHash.remove(_tick) ?? const <(int, int)>[]) {
      if (theirs != fp) onDesync?.call(slot, _tick);
    }
  }

  /// Another device's fingerprint after [tick]; it may be ahead of us or behind.
  void checkHash(int slot, int tick, int fingerprint) {
    final own = _ownHash[tick];
    if (own != null) {
      if (own != fingerprint) onDesync?.call(slot, tick);
    } else if (tick > _tick && tick <= _tick + 10 * Balance.ticksPerSecond) {
      (_earlyHash[tick] ??= []).add((slot, fingerprint));
    }
  }
}
