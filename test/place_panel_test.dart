import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/balance.dart';
import 'package:rajon/core/map/world_data.dart';
import 'package:rajon/core/places/shops.dart';
import 'package:rajon/ui/place_panel.dart';

void main() {
  test('every role that sells something lists only items it sells', () {
    for (final r in SiteRole.values) {
      for (final o in ordersFor(r, crew: 2, back: [0])) {
        expect(sellerOf(o.item), r, reason: '${o.item} at $r');
      }
    }
    final sold = {
      for (final r in SiteRole.values) ...ordersFor(r, crew: 1, back: [0]).map((o) => o.item),
    };
    expect(sold, ShopItem.values.toSet());
    expect(ordersFor(SiteRole.workshop).where((o) => o.item == ShopItem.paint), hasLength(Balance.paints.length));
  });
}
