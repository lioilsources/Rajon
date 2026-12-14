import 'package:rajon/core/balance.dart';
import 'package:rajon/core/fixed_step.dart';
import 'package:test/test.dart';

void main() {
  test('one 60 Hz frame is one step', () {
    final s = FixedStepper();
    expect(s.advance(Balance.tickDt), 1);
  });

  test('short frames accumulate', () {
    final s = FixedStepper();
    expect(s.advance(Balance.tickDt * 0.5), 0);
    expect(s.advance(Balance.tickDt * 0.6), 1);
  });

  test('a stall is capped and the backlog dropped', () {
    final s = FixedStepper();
    expect(s.advance(1), Balance.maxStepsPerFrame);
    expect(s.advance(Balance.tickDt), 1);
  });
}
