import 'package:flutter/material.dart';

import '../game/input_scheme.dart';
import '../game/palette.dart';
import '../l10n/app_localizations.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l.settingsTitle)),
      body: ValueListenableBuilder<InputScheme>(
        valueListenable: Settings.scheme,
        builder: (context, scheme, _) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(l.schemeLabel, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 12),
            SegmentedButton<InputScheme>(
              key: const Key('schemeSwitch'),
              segments: [
                ButtonSegment(value: InputScheme.a, label: Text(l.schemeA)),
                ButtonSegment(value: InputScheme.b, label: Text(l.schemeB)),
              ],
              selected: {scheme},
              onSelectionChanged: (s) => Settings.setScheme(s.first),
            ),
            const SizedBox(height: 12),
            Text(l.schemeHint, style: const TextStyle(color: Palette.muted)),
          ],
        ),
      ),
    );
  }
}
