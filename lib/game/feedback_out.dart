import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'feedback.dart';
import 'input_scheme.dart';

/// Plays a [FeedbackFrame]: sound effects, loops, the player's quips and vibration.
class FeedbackOut {
  /// Widget tests have no audio plugin.
  static final bool _silent = Platform.environment.containsKey('FLUTTER_TEST');

  /// Store video: every sound goes to the log with its wall-clock time, so
  /// bin/video-sound.py can lay the sounds under the silent screen recording.
  static const bool _log = bool.fromEnvironment('STORE_SHOTS');

  /// Language of the voice lines (cs or en), set by the screen from the app's locale.
  String lang = 'cs';

  final Map<Loop, _Loop> _loops = {for (final l in Loop.values) l: _Loop(l.file)};
  final math.Random _rng = math.Random();
  AudioPlayer? _voice, _shoutVoice;

  Future<void> load() async {
    if (_silent) return;
    try {
      await FlameAudio.audioCache.loadAll([
        for (final c in Cue.values) ...c.files,
        for (final l in Loop.values) l.file,
      ]);
    } catch (_) {
      // Without sound the game still plays.
    }
  }

  /// One sound now (interface: the shop bell when a place opens).
  void cue(Cue c, [double volume = 1]) {
    final f = FeedbackFrame()..play(c, volume);
    _sounds(f);
  }

  void play(FeedbackFrame f) {
    if (_silent) return;
    if (_log) _logFrame(f);
    final on = Settings.sound.value;
    final sfx = on ? Settings.sfxVolume.value : 0.0;
    _sounds(f);
    for (final l in Loop.values) {
      _loops[l]!.set((f.loops[l] ?? 0) * sfx, rate: l.isEngine ? f.engineRate : null);
    }
    final q = f.quip;
    if (q != null) quip.value = q;
    if (q != null && on && Settings.voiceVolume.value > 0) _say(q);
    final s = f.shout;
    if (s != null) {
      // A hostile's shout: its own player, so it does not cut the hero off (plan Z5c).
      if (q == null) quip.value = s.$1;
      if (on && Settings.voiceVolume.value > 0) {
        final old = _shoutVoice;
        _shoutVoice = AudioPlayer();
        if (old != null) unawaited(old.dispose().catchError((_) {}));
        unawaited(
          _shoutVoice!
              .play(AssetSource('audio/voice/$lang/${s.$1}.wav'), volume: Settings.voiceVolume.value * s.$2)
              .catchError((_) {}),
        );
      }
    }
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

  /// The last quip said (its ARB key), for the subtitle; the screen clears it.
  final ValueNotifier<String?> quip = ValueNotifier(null);

  void _sounds(FeedbackFrame f) {
    if (_silent || !Settings.sound.value) return;
    final sfx = Settings.sfxVolume.value;
    if (sfx <= 0) return;
    for (final (cue, volume) in f.sounds) {
      final file = cue.file(_rng.nextInt(cue.variants));
      unawaited(FlameAudio.play(file, volume: volume * sfx).then((_) {}, onError: (_) {}));
    }
  }

  void _say(String key) {
    final old = _voice;
    _voice = AudioPlayer();
    if (old != null) unawaited(old.dispose().catchError((_) {}));
    unawaited(
      _voice!.play(AssetSource('audio/voice/$lang/$key.wav'), volume: Settings.voiceVolume.value).catchError((_) {}),
    );
  }

  void _logFrame(FeedbackFrame f) {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final (cue, volume) in f.sounds) {
      debugPrint('CUE $now ${cue.file()} ${volume.toStringAsFixed(2)}');
    }
    for (final l in Loop.values) {
      final loop = _loops[l]!;
      final volume = f.loops[l] ?? 0;
      if ((volume - loop.logged).abs() > 0.03 || (volume == 0 && loop.logged > 0)) {
        loop.logged = volume;
        debugPrint('LOOP $now ${l.file} ${volume.toStringAsFixed(2)}');
      }
    }
    final q = f.quip;
    if (q != null) debugPrint('CUE $now voice/$lang/$q.wav 1.00');
    final s = f.shout;
    if (s != null) debugPrint('CUE $now voice/$lang/${s.$1}.wav ${s.$2.toStringAsFixed(2)}');
  }

  /// Silence (pause, leaving the game).
  void stop() {
    for (final l in _loops.values) {
      l.set(0);
    }
  }

  void dispose() {
    for (final l in _loops.values) {
      l.dispose();
    }
    for (final v in [_voice, _shoutVoice]) {
      if (v != null) unawaited(v.dispose().catchError((_) {}));
    }
    _voice = _shoutVoice = null;
  }
}

/// A looping sound whose volume (and rate) follows the game every frame.
class _Loop {
  _Loop(this.file);

  final String file;
  AudioPlayer? _player;
  bool _starting = false;
  double _volume = 0, _rate = 1;

  /// Last volume written to the store-video log.
  double logged = 0;

  void set(double volume, {double? rate}) {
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
    if (rate != null && (rate - _rate).abs() > 0.05) {
      _rate = rate;
      unawaited(p.setPlaybackRate(rate).catchError((_) {}));
    }
  }

  void dispose() {
    final p = _player;
    _player = null;
    if (p != null) unawaited(p.dispose().catchError((_) {}));
  }
}
