import 'package:flutter/foundation.dart';

/// Frame timings for the debug overlay. Smoothed, published a few times a second.
class DebugStats extends ChangeNotifier {
  double fps = 0;

  /// Milliseconds spent in simulation steps during one frame.
  double stepMs = 0;

  /// Milliseconds spent drawing one frame.
  double drawMs = 0;

  int steps = 0;

  /// Map tiles loaded and buildings drawn last frame.
  int tiles = 0;
  int buildings = 0;
  int vehicles = 0;

  /// Worst step and draw time (ms) since [resetPeaks], for the soak test.
  double peakStepMs = 0, peakDrawMs = 0;

  void resetPeaks() {
    peakStepMs = 0;
    peakDrawMs = 0;
  }

  double _acc = 0;
  int _frames = 0;
  double _stepSum = 0;
  double _drawSum = 0;

  void frame(double dt, double stepMicros, double drawMicros, int stepsRun) {
    _acc += dt;
    _frames++;
    _stepSum += stepMicros;
    _drawSum += drawMicros;
    steps = stepsRun;
    if (stepMicros / 1000 > peakStepMs) peakStepMs = stepMicros / 1000;
    if (drawMicros / 1000 > peakDrawMs) peakDrawMs = drawMicros / 1000;
    if (_acc < 0.5) return;
    fps = _frames / _acc;
    stepMs = _stepSum / _frames / 1000;
    drawMs = _drawSum / _frames / 1000;
    _acc = 0;
    _frames = 0;
    _stepSum = 0;
    _drawSum = 0;
    notifyListeners();
  }
}
