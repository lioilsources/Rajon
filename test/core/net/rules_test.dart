import 'package:rajon/core/net/rules.dart';
import 'package:test/test.dart';

import '../../../tool/net/rules.dart';

void main() {
  test('rules.dart is up to date', () {
    expect(rulesVersion, rulesHash(), reason: 'the core or the map changed: dart run tool/net/rules.dart');
  });
}
