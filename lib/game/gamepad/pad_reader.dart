import 'dart:async';

import 'package:flutter/foundation.dart';

import 'pad_keys.dart';
import 'pad_source.dart';

/// Keeps the last value of every element of one connected controller from the raw events
/// (Prompts/07-PLAN-gamepad.md, G0). A [partner] reader (the second player's, plan Z6a) reads
/// another controller: neither takes the one the other holds. Notifies listeners on every
/// change (the debug row).
class PadReader extends ChangeNotifier {
  PadReader(this.source);

  final PadSource source;

  /// The other player's reader, whose controller this one leaves alone.
  PadReader? partner;

  bool _taken(String padId) => partner?.id == padId;
  StreamSubscription<RawPadEvent>? _ev;
  StreamSubscription<PadConnection>? _con;

  /// The controller read, null = none.
  String? id;
  String name = '';
  bool get connected => id != null;

  /// Axes lx, ly, rx, ry (−1000..1000, right and up positive) and buttons 0..15 (0..1000).
  final List<int> axes = List.filled(4, 0);
  final List<int> buttons = List.filled(PadIdx.count, 0);

  /// The last distinct raw keys with their values (debug row: an unknown key shows here).
  final Map<String, double> raw = {};
  static const rawKeep = 8;

  /// Called on a change of [connected] (true = a controller is read now).
  void Function(bool connected)? onConnection;

  void start() {
    _ev ??= source.events.listen(_event);
    _con ??= source.connections.listen(_connection);
  }

  /// Asks the source which controllers are connected (at start and after a return from the
  /// background: controllers connected before send no event). Errors (no plugin) = none.
  Future<void> refresh() async {
    List<PadInfo> pads;
    try {
      pads = await source.list();
    } catch (_) {
      pads = const [];
    }
    final cur = id;
    if (cur != null && !pads.any((p) => p.id == cur)) _drop();
    if (id == null) {
      final free = pads.where((p) => !_taken(p.id)).firstOrNull;
      if (free != null) _adopt(free.id, free.name);
    }
  }

  /// Lets go of the controller without looking for another (it goes to the partner).
  void release() {
    if (id != null) _drop();
  }

  /// Reads controller [padId] from now on (handed over by the partner).
  void take(String padId, String padName) => _adopt(padId, padName);

  void _connection(PadConnection c) {
    if (c.connected) {
      if (id == null && !_taken(c.id)) _adopt(c.id, c.name);
    } else if (c.id == id) {
      _drop();
      // Another controller may still be there.
      unawaited(refresh());
    }
  }

  void _adopt(String padId, String padName) {
    id = padId;
    name = padName;
    _zero();
    onConnection?.call(true);
    notifyListeners();
  }

  void _drop() {
    id = null;
    name = '';
    _zero();
    onConnection?.call(false);
    notifyListeners();
  }

  void _zero() {
    axes.fillRange(0, axes.length, 0);
    buttons.fillRange(0, buttons.length, 0);
  }

  void _event(RawPadEvent e) {
    // An event of an unknown controller while none is read: it was connected before start.
    if (id == null && !_taken(e.id)) _adopt(e.id, name);
    if (e.id != id) return;
    raw.remove(e.key);
    raw[e.key] = e.value;
    if (raw.length > rawKeep) raw.remove(raw.keys.first);
    apply(e.key, e.value);
    notifyListeners();
  }

  /// Applies one raw element value (public for tests).
  void apply(String key, double value) {
    switch (padKey(key)) {
      case PadButtonKey(:final index):
        buttons[index] = perMille(value, lo: 0);
      case PadAxisKey(:final axis, :final flip):
        axes[axis] = perMille(flip ? -value : value);
      case PadDpadKey(:final x, :final flip):
        final v = flip ? -value : value;
        final neg = perMille(-v, lo: 0), pos = perMille(v, lo: 0);
        if (x) {
          buttons[PadIdx.left] = neg;
          buttons[PadIdx.right] = pos;
        } else {
          buttons[PadIdx.down] = neg;
          buttons[PadIdx.up] = pos;
        }
      case null:
        break;
    }
  }

  /// One line for the debug panel: axes, pressed buttons and the last raw keys.
  String describe() {
    final down = [
      for (var i = 0; i < buttons.length; i++)
        if (buttons[i] > 0) '${_names[i]}${buttons[i] < 1000 ? ':${buttons[i]}' : ''}',
    ];
    final last = raw.entries.toList().reversed.take(3).map((e) => '${e.key}=${e.value.toStringAsFixed(2)}');
    return '$name · L ${axes[0]},${axes[1]} R ${axes[2]},${axes[3]} · ${down.join(' ')} · ${last.join(' ')}';
  }

  static const _names = ['A', 'B', 'X', 'Y', 'L1', 'R1', 'L2', 'R2', '⋯', '≡', 'L3', 'R3', '↑', '↓', '←', '→'];

  @override
  void dispose() {
    unawaited(_ev?.cancel());
    unawaited(_con?.cancel());
    _ev = null;
    _con = null;
    super.dispose();
  }
}
