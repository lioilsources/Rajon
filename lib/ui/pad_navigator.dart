import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/balance.dart';
import '../game/gamepad/pad.dart';
import '../game/gamepad/pad_keys.dart';
import '../game/gamepad/pad_reader.dart';

/// Screens and panels with a controller (Prompts/07-PLAN-gamepad.md, G3): the d-pad or the left
/// stick moves the focus, A presses the focused control, B or ≡ goes back. Idle while the game
/// itself reads the controller ([Pad.gameOwns]). Buttons held when it takes over are ignored until
/// released, so the A that opened a panel does not press inside it.
class PadNavigator extends StatefulWidget {
  const PadNavigator({super.key, required this.pad, required this.navigatorKey, required this.child});

  final PadReader pad;
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  /// True while a screen (the big map) uses the sticks itself; the d-pad still moves the focus.
  static final ValueNotifier<bool> sticksTaken = ValueNotifier(false);

  @override
  State<PadNavigator> createState() => _PadNavigatorState();
}

class _PadNavigatorState extends State<PadNavigator> {
  final List<int> _prev = List.filled(PadIdx.count, 0);
  final Set<int> _blocked = {};
  TraversalDirection? _dir;
  Timer? _repeat;

  @override
  void initState() {
    super.initState();
    widget.pad.addListener(_onPad);
    Pad.gameOwns.addListener(_onOwner);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  /// Esc goes back from a screen or panel, as B does (the game itself pauses on Esc).
  bool _onKey(KeyEvent e) {
    if (e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.escape || Pad.gameOwns.value) return false;
    final nav = widget.navigatorKey.currentState;
    if (nav == null || !nav.canPop()) return false;
    unawaited(nav.maybePop());
    return true;
  }

  @override
  void dispose() {
    _repeat?.cancel();
    HardwareKeyboard.instance.removeHandler(_onKey);
    widget.pad.removeListener(_onPad);
    Pad.gameOwns.removeListener(_onOwner);
    super.dispose();
  }

  /// The game handed the controller over (a panel opened): ignore what is held now.
  void _onOwner() {
    if (Pad.gameOwns.value) {
      _setDir(null);
      return;
    }
    final b = widget.pad.buttons;
    for (var i = 0; i < b.length; i++) {
      if (b[i] > 0) _blocked.add(i);
    }
  }

  void _onPad() {
    final b = widget.pad.buttons;
    _blocked.removeWhere((i) => b[i] == 0);
    if (Pad.gameOwns.value || !widget.pad.connected) {
      _prev.setAll(0, b);
      _setDir(null);
      return;
    }
    bool pressed(int i) => !_blocked.contains(i) && b[i] > 0 && _prev[i] == 0;
    final a = pressed(PadIdx.a), back = pressed(PadIdx.b) || pressed(PadIdx.menu);
    _prev.setAll(0, b);

    _setDir(_direction());
    if (a) _activate();
    if (back) unawaited(widget.navigatorKey.currentState?.maybePop());
  }

  TraversalDirection? _direction() {
    final b = widget.pad.buttons;
    bool held(int i) => !_blocked.contains(i) && b[i] > 0;
    if (held(PadIdx.up)) return TraversalDirection.up;
    if (held(PadIdx.down)) return TraversalDirection.down;
    if (held(PadIdx.left)) return TraversalDirection.left;
    if (held(PadIdx.right)) return TraversalDirection.right;
    if (PadNavigator.sticksTaken.value) return null;
    final x = widget.pad.axes[0] / 1000, y = widget.pad.axes[1] / 1000;
    const on = Balance.padStickYOn;
    if (y.abs() >= x.abs()) {
      if (y >= on) return TraversalDirection.up;
      if (y <= -on) return TraversalDirection.down;
    } else {
      if (x >= on) return TraversalDirection.right;
      if (x <= -on) return TraversalDirection.left;
    }
    return null;
  }

  /// Moves once on a new direction, then repeats while it is held.
  void _setDir(TraversalDirection? d) {
    if (d == _dir) return;
    _dir = d;
    _repeat?.cancel();
    _repeat = null;
    if (d == null) return;
    _move(d);
    _repeat = Timer(const Duration(milliseconds: Balance.padRepeatFirstMs), () {
      _repeat = Timer.periodic(const Duration(milliseconds: Balance.padRepeatMs), (_) => _move(d));
    });
  }

  void _showFocus() => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;

  /// The first control on screen when nothing is focused yet; true if it moved there.
  bool _focusFirst() {
    final f = FocusManager.instance.primaryFocus;
    if (f != null && f.context != null && f is! FocusScopeNode && f.canRequestFocus && f.skipTraversal == false) {
      return false;
    }
    final scope = widget.navigatorKey.currentState?.focusNode.enclosingScope;
    final node = f ?? scope;
    node?.nextFocus();
    return true;
  }

  void _move(TraversalDirection d) {
    _showFocus();
    if (_focusFirst()) return;
    FocusManager.instance.primaryFocus?.focusInDirection(d);
  }

  void _activate() {
    _showFocus();
    if (_focusFirst()) return;
    final ctx = FocusManager.instance.primaryFocus?.context;
    if (ctx != null) Actions.maybeInvoke(ctx, const ActivateIntent());
  }

  @override
  Widget build(BuildContext context) => Listener(
    // A touch hides the focus ring again.
    onPointerDown: (_) => FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic,
    child: widget.child,
  );
}
