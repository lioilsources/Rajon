import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/core/look/attributes.dart';
import 'package:rajon/core/look/recipe.dart';
import 'package:rajon/core/look/wardrobe.dart';
import 'package:rajon/core/intent.dart';
import 'package:rajon/core/sim.dart';
import 'package:rajon/core/vec2.dart';

void main() {
  test('a recipe keeps only known attributes and fills in the defaults', () {
    final r = Recipe({'hair_style': 'afro', 'wings': 'big', 'glasses': 'monocle'});
    expect(r.attrs, {'hair_style': 'afro'});
    expect(r['glasses'], lookAttributes['glasses']!.first);
    expect(r.full.keys, lookAttributes.keys);
    expect(r.withAttr('glasses', 'round')['glasses'], 'round');
  });

  test('a recipe reads back, also from an Avatar game pack', () {
    final r = Recipe({'gender': 'woman', 'hair_style': 'bun', 'headwear': 'beret'});
    expect(Recipe.fromJson(r.toJson()), r);
    expect(r.toJson()['v'], lookAttrsVersion);
    final pack = {
      'format': 1,
      'attrs_version': 2,
      'name': 'Jirka',
      'attrs': {'gender': 'man', 'hair_style': 'buzz', 'beard': 'stubble', 'height': 'tall'},
      'portrait': 'portrait.png',
    };
    expect(Recipe.fromJson(pack)['beard'], 'stubble');
    expect(Recipe.fromJson('nonsense'), Recipe());
  });

  test('looks by chance differ and repeat for the same seed', () {
    expect(Recipe.random(5), Recipe.random(5));
    expect({for (var i = 0; i < 30; i++) Recipe.random(i)}.length, greaterThan(25));
  });

  test('the wardrobe goes into the save and comes back', () {
    final sim = Sim(seed: 3);
    sim.wardrobe
      ..setPlayer(0, Recipe({'hair_style': 'mohawk', 'outfit_color': 'pink'}))
      ..crew[4] = Recipe({'headwear': 'cap'})
      ..gang = const GangStyle(name: 'Dejvičtí', colourA: 3, colourB: 7, emblem: 5);
    final back = Sim.fromJson(sim.toJson());
    expect(back.wardrobe.player(0)['hair_style'], 'mohawk');
    expect(back.wardrobe.crewMember(4)['headwear'], 'cap');
    expect(back.wardrobe.crewMember(2), Recipe.random(2));
    expect(back.wardrobe.gang, sim.wardrobe.gang);
  });

  test('a save from before the wardrobe gets the default looks', () {
    final json = Sim(seed: 3).toJson()
      ..['v'] = 8
      ..remove('look');
    final back = Sim.fromJson(json);
    expect(back.wardrobe.player(0), Wardrobe.defaultPlayer);
    expect(back.wardrobe.gang, const GangStyle());
  });

  test('a broken gang entry falls back to the defaults', () {
    final g = GangStyle.fromJson({'name': 'x' * 100, 'a': 99, 'b': -1, 'e': 'star'});
    expect(g.name.length, GangStyle.nameMax);
    expect((g.colourA, g.colourB, g.emblem), (0, 1, 0));
  });

  test('the look does not change the course of the game', () {
    final a = Sim(seed: 9);
    final b = Sim(seed: 9)..wardrobe.setPlayer(0, Recipe.random(77));
    for (var i = 0; i < 120; i++) {
      a.step(const [PlayerIntent(move: Vec2(0.3, -1), fire: true)]);
      b.step(const [PlayerIntent(move: Vec2(0.3, -1), fire: true)]);
    }
    expect(a.fingerprint(), b.fingerprint());
  });
}
