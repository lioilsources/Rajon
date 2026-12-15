import 'dart:async';
import 'dart:io';

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/services.dart';

import 'feedback.dart';
import 'input_scheme.dart';

/// Plays a [FeedbackFrame]: sound effects, the engine loop and vibration.
class FeedbackOut {
  /// Widget tests have no audio plugin.
  static final bool _silent = Platform.environment.containsKey('FLUTTER_TEST');

  AudioPlayer? _engine;
  bool _engineStarting = false;
  double _rate = 1;

  Future<void> load() async {
    if (_silent) return;
    try {
      await FlameAudio.audioCache.loadAll([for (final c in Cue.values) c.file, 'engine.wav']);
    } catch (_) {
      // Without sound the game still plays.
    }
  }

  void play(FeedbackFrame f) {
    if (_silent) return;
    final sound = Settings.sound.value;
    if (sound) {
      for (final (cue, volume) in f.sounds) {
        unawaited(FlameAudio.play(cue.file, volume: volume).then((_) {}, onError: (_) {}));
      }
    }
    _engineLoop(sound ? f.engineVolume : 0, f.engineRate);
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
  }

  void dispose() {
    final e = _engine;
    _engine = null;
    if (e != null) unawaited(e.dispose().catchError((_) {}));
  }
}
