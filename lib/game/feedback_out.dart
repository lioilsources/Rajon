import 'dart:async';
import 'dart:io';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'feedback.dart';
import 'input_scheme.dart';

/// Plays a [FeedbackFrame]: sound effects, the engine loop and vibration.
class FeedbackOut {
  /// Widget tests have no audio plugin.
  static final bool _silent = Platform.environment.containsKey('FLUTTER_TEST');

  /// Store video: every sound goes to the log with its wall-clock time, so
  /// bin/video-sound.py can lay the sounds under the silent screen recording.
  static const bool _log = bool.fromEnvironment('STORE_SHOTS');

  AudioPlayer? _engine;
  final _Loop _rain = _Loop('rain.wav'), _wind = _Loop('wind.wav');
  double _loggedVolume = 0, _loggedRate = 1;
  bool _engineStarting = false;
  double _rate = 1;

  Future<void> load() async {
    if (_silent) return;
    try {
      await FlameAudio.audioCache.loadAll([for (final c in Cue.values) c.file, 'engine.wav', 'rain.wav', 'wind.wav']);
    } catch (_) {
      // Without sound the game still plays.
    }
  }

  void play(FeedbackFrame f) {
    if (_silent) return;
    if (_log) _logFrame(f);
    final sound = Settings.sound.value;
    if (sound) {
      for (final (cue, volume) in f.sounds) {
        unawaited(FlameAudio.play(cue.file, volume: volume).then((_) {}, onError: (_) {}));
      }
    }
    _engineLoop(sound ? f.engineVolume : 0, f.engineRate);
    _rain.set(sound ? f.rainVolume : 0);
    _wind.set(sound ? f.windVolume : 0);
    if (Settings.vibration.value) {
      switch (f.haptic) {
        case Haptic.light:
          unawaited(HapticFeedback.lightImpact());
        case Haptic.medium:
          unawaited(HapticFeedback.mediumImpact());
        case Haptic.heavy:
          unawaited(HapticFeedback.heavyImpact());
        case null:
          break;
      }
    }
  }

  void _logFrame(FeedbackFrame f) {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final (cue, volume) in f.sounds) {
      debugPrint('CUE $now ${cue.file} ${volume.toStringAsFixed(2)}');
    }
    final v = f.engineVolume, r = f.engineRate;
    if ((v - _loggedVolume).abs() > 0.05 ||
        (v > 0 && (r - _loggedRate).abs() > 0.05) ||
        (v == 0 && _loggedVolume > 0)) {
      _loggedVolume = v;
      _loggedRate = r;
      debugPrint('ENGINE $now ${v.toStringAsFixed(2)} ${r.toStringAsFixed(2)}');
    }
    for (final (loop, volume) in [(_rain, f.rainVolume), (_wind, f.windVolume)]) {
      if ((volume - loop.logged).abs() > 0.03 || (volume == 0 && loop.logged > 0)) {
        loop.logged = volume;
        debugPrint('LOOP $now ${loop.file} ${volume.toStringAsFixed(2)}');
      }
    }
  }

  void _engineLoop(double volume, double rate) {
    final e = _engine;
    if (volume <= 0) {
      if (e != null && e.state == PlayerState.playing) unawaited(e.pause().catchError((_) {}));
      return;
    }
    if (e == null) {
      if (_engineStarting) return;
      _engineStarting = true;
      FlameAudio.loop('engine.wav', volume: volume).then((p) => _engine = p, onError: (_) {});
      return;
    }
    if (e.state != PlayerState.playing) unawaited(e.resume().catchError((_) {}));
    unawaited(e.setVolume(volume).catchError((_) {}));
    if ((rate - _rate).abs() > 0.05) {
      _rate = rate;
      unawaited(e.setPlaybackRate(rate).catchError((_) {}));
    }
  }

  /// Silence (pause, leaving the game).
  void stop() {
    final e = _engine;
    if (e != null) unawaited(e.pause().catchError((_) {}));
    _rain.set(0);
    _wind.set(0);
  }

  void dispose() {
    final e = _engine;
    _engine = null;
    if (e != null) unawaited(e.dispose().catchError((_) {}));
    _rain.dispose();
    _wind.dispose();
  }
}

/// A looping ambient sound whose volume follows the weather (M8).
class _Loop {
  _Loop(this.file);

  final String file;
  AudioPlayer? _player;
  bool _starting = false;
  double _volume = 0;

  /// Last volume written to the store-video log.
  double logged = 0;

  void set(double volume) {
    final p = _player;
    if (volume <= 0.01) {
      if (p != null && p.state == PlayerState.playing) unawaited(p.pause().catchError((_) {}));
      _volume = 0;
      return;
    }
    if (p == null) {
      if (_starting) return;
      _starting = true;
      FlameAudio.loop(file, volume: volume).then((p) => _player = p, onError: (_) {});
      return;
    }
    if (p.state != PlayerState.playing) unawaited(p.resume().catchError((_) {}));
    if ((volume - _volume).abs() > 0.02) {
      _volume = volume;
      unawaited(p.setVolume(volume).catchError((_) {}));
    }
  }

  void dispose() {
    final p = _player;
    _player = null;
    if (p != null) unawaited(p.dispose().catchError((_) {}));
  }
}
