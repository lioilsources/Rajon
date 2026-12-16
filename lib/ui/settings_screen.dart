import 'package:flutter/material.dart';

import '../core/balance.dart';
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
            const SizedBox(height: 32),
            ValueListenableBuilder<double>(
              valueListenable: Settings.buildingHeight,
              builder: (context, h, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(l.heightLabel, style: Theme.of(context).textTheme.titleMedium)),
                      Text(l.heightValue((h * 100).round())),
                    ],
                  ),
                  Slider(
                    key: const Key('heightSlider'),
                    value: h,
                    min: Balance.maxDrawHeightFactorMin,
                    max: Balance.maxDrawHeightFactorMax,
                    divisions: 12,
                    onChanged: (v) => Settings.buildingHeight.value = v,
                    onChangeEnd: Settings.setBuildingHeight,
                  ),
                  Text(l.heightHint, style: const TextStyle(color: Palette.muted)),
                ],
              ),
            ),
            const SizedBox(height: 24),
            ValueListenableBuilder<bool>(
              valueListenable: Settings.sound,
              builder: (context, v, _) => SwitchListTile(
                key: const Key('soundSwitch'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.soundToggle),
                value: v,
                onChanged: Settings.setSound,
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: Settings.vibration,
              builder: (context, v, _) => SwitchListTile(
                key: const Key('vibrationSwitch'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.vibrationToggle),
                value: v,
                onChanged: Settings.setVibration,
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: Settings.dayNight,
              builder: (context, v, _) => SwitchListTile(
                key: const Key('dayNightSwitch'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.dayNightToggle),
                subtitle: Text(l.dayNightHint, style: const TextStyle(color: Palette.muted)),
                value: v,
                onChanged: Settings.setDayNight,
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: Settings.weather,
              builder: (context, v, _) => SwitchListTile(
                key: const Key('weatherSwitch'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.weatherToggle),
                subtitle: Text(l.weatherHint, style: const TextStyle(color: Palette.muted)),
                value: v,
                onChanged: Settings.setWeather,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
