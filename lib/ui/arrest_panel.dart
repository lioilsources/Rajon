import 'package:flutter/material.dart';

import '../core/law/law.dart';
import '../game/palette.dart';
import '../game/rajon_game.dart';
import '../l10n/app_localizations.dart';

/// Caught by the police (plan Z3): give up, bribe or run. The game waits for the answer.
class ArrestPanel extends StatelessWidget {
  const ArrestPanel({super.key, required this.game});

  final RajonGame game;

  void _answer(BuildContext context, ArrestChoice c) {
    game.answerArrest(c);
    // Short of money for a bribe the offer stays; anything else closes the panel.
    // Over the network the answer goes out with the next tick.
    if (game.sim.law.arrest == null || game.net != null) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final a = game.sim.law.arrest;
    if (a == null) return const SizedBox.shrink();
    final money = game.self.money;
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
              onPressed: () => _answer(context, ArrestChoice.surrender),
              child: Text(a.level >= 2 ? l.arrestSurrenderAmmo(fine) : l.arrestSurrender(fine)),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('arrestBribe'),
              onPressed: canBribe ? () => _answer(context, ArrestChoice.bribe) : null,
              child: Text(canBribe ? l.arrestBribe(bribe) : l.arrestBribeShort(bribe)),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              key: const Key('arrestFlee'),
              onPressed: () => _answer(context, ArrestChoice.flee),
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
