import 'package:rajon/core/traffic/road_net.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// Two lanes per direction (dogfood 17. 12.): Evropská-like roads with lane discipline.
void main() {
  final net = crossroads(twoLanes: {Arm.north, Arm.south});

  List<Lane> lanesOf(Arm a, {required bool forward}) => [
    for (final l in net.lanes)
      if (l.edge == a.index && l.forward == forward) l,
  ]..sort((x, y) => x.index.compareTo(y.index));

  test('a two-lane road has two lanes each way, side by side right of the centre line', () {
    final inbound = lanesOf(Arm.north, forward: true);
    final outbound = lanesOf(Arm.north, forward: false);
    expect(inbound.map((l) => (l.index, l.count)), [(0, 2), (1, 2)]);
    expect(outbound.length, 2);
    expect(inbound[0].offset, closeTo(1.75, 1e-9));
    expect(inbound[1].offset, closeTo(5.25, 1e-9));
    expect(inbound[0].opposite, outbound[0].id, reason: 'the inner lanes face each other');
    expect(inbound[1].opposite, -1);
    expect(lanesOf(Arm.east, forward: true).single.count, 1);
  });

  test('left turns from the left lane, right turns from the right lane, straight lane by lane', () {
    final inbound = lanesOf(Arm.north, forward: true); // heading south into the junction
    Set<Turn> turns(Lane l) => {for (final c in l.out) net.connectors[c].turn};
    expect(turns(inbound[0]), containsAll([Turn.straight, Turn.left]));
    expect(turns(inbound[0]), isNot(contains(Turn.right)));
    expect(turns(inbound[1]), {Turn.straight, Turn.right});
    // Straight on into the two-lane south arm keeps the lane.
    for (final l in inbound) {
      final straight = l.out.map((c) => net.connectors[c]).where((c) => c.turn == Turn.straight);
      expect(straight.map((c) => net.lanes[c.toLane].index), [l.index]);
    }
    // From a one-lane arm, turning into the two-lane road: right into the right lane.
    final east = lanesOf(Arm.east, forward: true).single;
    final right = east.out.map((c) => net.connectors[c]).firstWhere((c) => c.turn == Turn.right);
    expect(net.lanes[right.toLane].index, 1);
  });
}
