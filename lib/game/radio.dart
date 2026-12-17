import 'dart:async';
import 'dart:io';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

import '../core/balance.dart';
import 'input_scheme.dart';

/// The car radio (sound plan Z3): made-up stations of original music. A station plays on while
/// nobody listens, so tuning in lands in the middle of a track, after the host's short ident.
class CarRadio {
  CarRadio({Stopwatch? clock}) : _clock = clock ?? (Stopwatch()..start());

  static final bool _silent = Platform.environment.containsKey('FLUTTER_TEST');

  /// Tracks per station: assets/audio/music/st<station>_<n>.mp3.
  static const int tracks = 3;

  final Stopwatch _clock;

  /// Language of the host's idents (cs or en).
  String lang = 'cs';

  /// The station heard now (0 = silent).
  int station = 0;

  /// A station was picked (0 = off), for the screen to name it.
  ValueChanged<int>? onTuned;

  AudioPlayer? _player;
  StreamSubscription<void>? _done;
  double _volume = -1;
  bool _wantOn = false;

  /// The track and the offset into it a station broadcasts at [seconds] of its clock.
  static (String, Duration) trackAt(int station, double seconds) {
    final n = (seconds / Balance.radioTrack).floor();
    final i = (n + station) % tracks + 1;
    final offset = seconds - n * Balance.radioTrack;
    return ('audio/music/st${station}_$i.mp3', Duration(milliseconds: (offset * 1000).round()));
  }

  /// The next station (or off after the last), from the controller, the keyboard or the button.
  void step(int by) {
    unawaited(Settings.setRadio((Settings.radio.value + by) % (Settings.radioStations + 1)));
    onTuned?.call(Settings.radio.value);
  }

  /// Called every frame: plays the chosen station while the player drives.
  void update({required bool driving}) {
    _wantOn = driving;
    final want = driving && Settings.sound.value ? Settings.radio.value : 0;
    if (want != station) {
      station = want;
      _tune();
      return;
    }
    final v = Settings.musicVolume.value;
    if (station != 0 && (v - _volume).abs() > 0.02) {
      _volume = v;
      unawaited(_player?.setVolume(v).catchError((_) {}));
    }
  }

  void _tune() {
    _stopPlayer();
    if (station == 0 || _silent) return;
    final p = AudioPlayer();
    _player = p;
    _volume = Settings.musicVolume.value;
    final s = station;
    final ident = 'audio/voice/$lang/radioHost$s${_clock.elapsed.inMinutes % 2 + 1}.wav';
    _done = p.onPlayerComplete.listen((_) => _playTrack(p, s));
    unawaited(p.play(AssetSource(ident), volume: _volume).catchError((_) => _playTrack(p, s)));
  }

  void _playTrack(AudioPlayer p, int s) {
    if (_player != p || station != s || !_wantOn) return;
    final (file, offset) = trackAt(s, _clock.elapsed.inMilliseconds / 1000);
    unawaited(() async {
      try {
        await p.setSource(AssetSource(file));
        await p.seek(offset);
        await p.setVolume(Settings.musicVolume.value);
        await p.resume();
      } catch (_) {
        // A missing track is silence, not a crash.
      }
    }());
  }

  void _stopPlayer() {
    unawaited(_done?.cancel());
    _done = null;
    final p = _player;
    _player = null;
    if (p != null) unawaited(p.dispose().catchError((_) {}));
  }

  /// Silence (pause, leaving the game); [update] tunes in again.
  void stop() {
    station = 0;
    _stopPlayer();
  }

  void dispose() => stop();
}

/// The title screen's music loop.
class TitleMusic {
  TitleMusic._();

  static AudioPlayer? _player;
  static final bool _silent = Platform.environment.containsKey('FLUTTER_TEST');

  static void start() {
    if (_silent || _player != null || !Settings.sound.value || Settings.musicVolume.value <= 0) return;
    final p = AudioPlayer();
    _player = p;
    unawaited(() async {
      try {
        await p.setReleaseMode(ReleaseMode.loop);
        await p.play(AssetSource('audio/music/title.mp3'), volume: Settings.musicVolume.value);
      } catch (_) {}
    }());
  }

  static void stop() {
    final p = _player;
    _player = null;
    if (p != null) unawaited(p.dispose().catchError((_) {}));
  }
}
