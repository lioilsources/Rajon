import 'dart:io';

import 'package:test/test.dart';

/// lib/core must stay pure Dart: no Flutter, no Flame, no clocks, no global randomness.
void main() {
  test('core imports neither Flutter nor Flame and uses no wall clock or Random', () {
    final banned = RegExp(r"package:flutter|package:flame|DateTime\.now|Random\(|Stopwatch");
    final offenders = <String>[];
    for (final f in Directory('lib/core').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (banned.hasMatch(lines[i])) offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(offenders, isEmpty);
  });

  test('core takes sin, cos, atan2, exp and pow from DMath, not the platform libm (plan Z6b)', () {
    final banned = RegExp(r"\bmath\.(sin|cos|tan|asin|acos|atan|atan2|exp|log|pow)\(");
    final offenders = <String>[];
    for (final f in Directory('lib/core').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (banned.hasMatch(lines[i])) offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
    expect(offenders, isEmpty);
  });
}
