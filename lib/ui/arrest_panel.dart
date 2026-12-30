import 'package:flutter/material.dart';

import '../core/law/law.dart';
import '../game/palette.dart';
import '../game/rajon_game.dart';
import '../l10n/app_localizations.dart';

/// Caught by the police (plan Z3): give up, bribe or run. The game waits for the answer.
class ArrestPanel extends StatefulWidget {
  const ArrestPanel({super.key, required this.game});

  final RajonGame game;

  @override
  State<ArrestPanel> createState() => _ArrestPanelState();
}

class _ArrestPanelState extends State<ArrestPanel> {
  RajonGame get game => widget.game;

  /// Kept while the panel slides away.
  late final Arrest? _arrest = game.arrestHere;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    game.hudTick.addListener(_check);
  }

  @override
  void dispose() {
    game.hudTick.removeListener(_check);
    super.dispose();
  }

  /// Over the network the time to answer runs out, or another player clears the wanted level.
  void _check() {
    if (game.net != null && !identical(game.arrestHere, _arrest)) _close();
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).pop();
  }

  void _answer(ArrestChoice c) {
    if (_closed) return;
    game.answerArrest(c);
    // Short of money for a bribe the offer stays; anything else closes the panel.
    // Over the network the answer goes out with the next tick.
    if (game.arrestHere == null || game.net != null) _close();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final a = _arrest;
    if (a == null) return const SizedBox.shrink();
    final money = a.player.money;
    final fine = a.fine.round().toString(), bribe = a.bribe.round().toString();
    final canBribe = money >= a.bribe;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Column(
          key: const Key('arrestPanel'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.local_police, color: Color(0xFF5AA0FF)),
                const SizedBox(width: 8),
                Text(
                  l.arrestTitle,
                  style: const TextStyle(color: Palette.text, fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(l.arrestBody('${a.level}'), style: const TextStyle(color: Palette.muted)),
            const SizedBox(height: 12),
            FilledButton(
              key: const Key('arrestSurrender'),
              autofocus: true,
              onPressed: () => _answer(ArrestChoice.surrender),
              child: Text(a.level >= 2 ? l.arrestSurrenderAmmo(fine) : l.arrestSurrender(fine)),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('arrestBribe'),
              onPressed: canBribe ? () => _answer(ArrestChoice.bribe) : null,
              child: Text(canBribe ? l.arrestBribe(bribe) : l.arrestBribeShort(bribe)),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('arrestFlee'),
              onPressed: () => _answer(ArrestChoice.flee),
              child: Text(l.arrestFlee),
            ),
            const SizedBox(height: 8),
            Text(l.arrestHint, style: const TextStyle(color: Palette.muted, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
