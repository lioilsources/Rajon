import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:ol1n_liveops/ol1n_liveops.dart';
import 'package:ol1n_telemetry/ol1n_telemetry.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/balance.dart';
import '../game/gamepad/pad.dart';
import '../game/desktop_window.dart';
import '../game/input_scheme.dart';
import '../game/palette.dart';
import '../l10n/app_localizations.dart';
import 'figure_lab_screen.dart';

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
              valueListenable: Settings.zoom,
              builder: (context, z, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(l.zoomLabel, style: Theme.of(context).textTheme.titleMedium)),
                      Text(l.heightValue((z * 100).round())),
                    ],
                  ),
                  Slider(
                    key: const Key('zoomSlider'),
                    value: z,
                    min: Balance.zoomMin,
                    max: Balance.zoomMax,
                    divisions: 12,
                    onChanged: (v) => Settings.zoom.value = v,
                    onChangeEnd: Settings.setZoom,
                  ),
                  Text(l.zoomHint, style: const TextStyle(color: Palette.muted)),
                ],
              ),
            ),
            const SizedBox(height: 24),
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
            for (final (key, label, which) in [
              ('sfxVolume', l.soundEffectsVolume, Settings.sfxVolume),
              ('voiceVolume', l.soundVoiceVolume, Settings.voiceVolume),
              ('musicVolume', l.soundMusicVolume, Settings.musicVolume),
            ])
              ValueListenableBuilder<double>(
                valueListenable: which,
                builder: (context, v, _) => Row(
                  children: [
                    SizedBox(width: 120, child: Text(label)),
                    Expanded(
                      child: Slider(
                        key: Key(key),
                        value: v,
                        divisions: 10,
                        onChanged: (x) => which.value = x,
                        onChangeEnd: (x) => Settings.setVolume(which, x),
                      ),
                    ),
                  ],
                ),
              ),
            ValueListenableBuilder<bool>(
              valueListenable: Settings.subtitles,
              builder: (context, v, _) => SwitchListTile(
                key: const Key('subtitlesSwitch'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.subtitlesToggle),
                subtitle: Text(l.subtitlesHint),
                value: v,
                onChanged: Settings.setSubtitles,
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
            const SizedBox(height: 24),
            Text(l.kbTitle, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            const KeyTable(key: Key('keyTable')),
            if (DesktopWindow.isDesktop)
              ValueListenableBuilder<bool>(
                valueListenable: Settings.fullscreen,
                builder: (context, v, _) => SwitchListTile(
                  key: const Key('fullscreenSwitch'),
                  contentPadding: EdgeInsets.zero,
                  title: Text(l.fullscreenToggle),
                  subtitle: Text(l.fullscreenHint, style: const TextStyle(color: Palette.muted)),
                  value: v,
                  onChanged: Settings.setFullscreen,
                ),
              ),
            const SizedBox(height: 24),
            Text(l.padTitle, style: Theme.of(context).textTheme.titleMedium),
            Text(l.padHint, style: const TextStyle(color: Palette.muted)),
            const SizedBox(height: 8),
            const PadTable(key: Key('padTable')),
            // Live raw state: a Backbone button the game does not know shows up here (release too).
            ListenableBuilder(
              listenable: Pad.reader,
              builder: (context, _) => Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l.padState(Pad.reader.connected ? Pad.reader.describe() : l.padNoneConnected),
                  key: const Key('padState'),
                  style: const TextStyle(color: Palette.muted, fontSize: 12),
                ),
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: Settings.padRotate,
              builder: (context, v, _) => SwitchListTile(
                key: const Key('padRotateSwitch'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.padRotate),
                value: v,
                onChanged: Settings.setPadRotate,
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: Settings.padInvertAim,
              builder: (context, v, _) => SwitchListTile(
                key: const Key('padInvertSwitch'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.padInvertAim),
                value: v,
                onChanged: Settings.setPadInvertAim,
              ),
            ),
            const SizedBox(height: 24),
            LiveOpsSettingsRows(
              key: const Key('aboutRows'),
              texts: LiveOpsSettingsTexts(
                statistics: l.statsToggle,
                statisticsHint: l.statsHint,
                rate: l.rateApp,
                contact: l.contactAuthor,
              ),
              // Only a build that can send anything offers to stop it.
              statistics: Telemetry.isConfigured ? Telemetry.isEnabled : null,
              onStatisticsChanged: Telemetry.setEnabled,
              onContact: () => unawaited(launchUrl(Uri(scheme: 'mailto', path: 'business@olin.now'))),
            ),
            if (!kReleaseMode)
              ListTile(
                key: const Key('figureLab'),
                contentPadding: EdgeInsets.zero,
                title: Text(l.figureLabTitle),
                subtitle: Text(l.figureLabHint, style: const TextStyle(color: Palette.muted)),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FigureLabScreen())),
              ),
            const SizedBox(height: 24),
            Text(l.tipsTitle, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            for (final t in [
              l.tipOffroad,
              l.tipJerrycan,
              l.tipSpeed,
              l.weaponBarHint,
              l.tipPolice,
              l.tipHated,
              l.tipMelee,
              l.tipRoll,
              l.tipReload,
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('• $t', style: const TextStyle(color: Palette.muted)),
              ),
          ],
        ),
      ),
    );
  }
}

/// The controller mapping (Prompts/07-PLAN-gamepad.md §2).
/// Keyboard and mouse (desktop, or a tablet with a keyboard): on foot and at the wheel.
class KeyTable extends StatelessWidget {
  const KeyTable({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ControlTable(
      rows: [
        ('WASD / ←↑→↓', l.padWalk, l.kbDrive),
        (l.kbMouse, l.padAim, l.padAim),
        (l.kbLeftButton, l.btnFire, l.padCarGun),
        (l.kbWheel, l.padNextWeapon, l.padNone),
        (l.kbZoomKeys, l.padZoom, l.padZoom),
        (l.kbSpace, l.btnJump, l.btnHandbrake),
        ('E', l.btnVehicle, l.btnVehicle),
        ('F', l.btnAct, l.btnAct),
        ('R', l.btnReload, l.btnDeck),
        ('G', l.btnMine, l.btnMine),
        ('H · N', l.padNone, '${l.btnHorn} · ${l.btnRadio}'),
        ('X', l.padCrew, l.btnDrop),
        ('Shift + WASD', l.padLook, l.padLook),
        ('Ctrl', l.padSprint, l.padNone),
        ('M / Tab · I', '${l.mapTitle} · ${l.kbInfo}', '${l.mapTitle} · ${l.kbInfo}'),
        ('Esc / P · F11', '${l.padPause} · ${l.fullscreenToggle}', '${l.padPause} · ${l.fullscreenToggle}'),
      ],
    );
  }
}

class PadTable extends StatelessWidget {
  const PadTable({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final rows = <(String, String, String)>[
      (l.padLeftStick, l.padWalk, l.padSteer),
      (l.padRightStick, l.padAim, l.padLook),
      ('R2', l.btnFire, l.padThrottle),
      ('L2', l.padLock, l.padBrake),
      ('L3', l.padSprint, l.padNone),
      ('R3', l.padZoom, l.padZoom),
      ('A', l.btnAct, l.btnAct),
      ('B', l.btnJump, '${l.btnHorn} (${l.btnDeck})'),
      ('Y', l.btnVehicle, l.btnVehicle),
      ('X', l.btnReload, l.btnMine),
      ('R1', l.padNextWeapon, l.padCarGun),
      ('L1', l.padCrew, l.btnDrop),
      (l.padDpad, l.padPrevNext, '${l.padMapInfo} · ← → ${l.btnRadio}'),
      ('≡ / ⋯', '${l.padPause} / ${l.mapTitle}', '${l.padPause} / ${l.mapTitle}'),
    ];
    return ControlTable(rows: rows);
  }
}

/// Controls by situation: the control, on foot, at the wheel.
class ControlTable extends StatelessWidget {
  const ControlTable({super.key, required this.rows});

  final List<(String, String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    const head = TextStyle(color: Palette.muted, fontWeight: FontWeight.w700);
    Widget cell(String t, [TextStyle? s]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Text(t, style: s),
    );
    return Table(
      columnWidths: const {0: IntrinsicColumnWidth()},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(children: [cell(l.padColControl, head), cell(l.padColFoot, head), cell(l.padColCar, head)]),
        for (final r in rows)
          TableRow(
            children: [
              cell(r.$1, const TextStyle(fontWeight: FontWeight.w700)),
              cell(r.$2),
              cell(r.$3),
            ],
          ),
      ],
    );
  }
}
