import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rajon/game/rajon_pack.dart';

Uint8List zip(Map<String, List<int>> files) {
  final a = Archive();
  for (final e in files.entries) {
    a.addFile(ArchiveFile(e.key, e.value.length, e.value));
  }
  return Uint8List.fromList(ZipEncoder().encode(a));
}

final png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0];

List<int> meta(Map<String, Object?> m) => utf8.encode(jsonEncode(m));

void main() {
  test('an Avatar game pack gives a name, a look and a portrait', () {
    final p = RajonPack.decode(
      zip({
        'rajon.json': meta({
          'format': 1,
          'attrs_version': 2,
          'name': ' Bára ',
          'attrs': {'gender': 'woman', 'hair_style': 'undercut', 'wings': 'big'},
          'portrait': 'portrait.png',
        }),
        'portrait.png': png,
      }),
    )!;
    expect(p.name, 'Bára');
    expect(p.recipe['hair_style'], 'undercut');
    expect(p.recipe.attrs.containsKey('wings'), isFalse);
    expect(p.portrait.take(4), png.take(4));
  });

  test('anything else is refused', () {
    final good = {'format': 1, 'attrs': <String, String>{}};
    expect(RajonPack.decode(Uint8List.fromList([1, 2, 3])), isNull);
    expect(RajonPack.decode(zip({'portrait.png': png})), isNull);
    expect(
      RajonPack.decode(
        zip({
          'rajon.json': meta({...good, 'format': 2}),
          'portrait.png': png,
        }),
      ),
      isNull,
    );
    expect(RajonPack.decode(zip({'rajon.json': meta(good)})), isNull);
    expect(RajonPack.decode(zip({'rajon.json': meta(good), 'portrait.png': utf8.encode('not a picture')})), isNull);
  });
}
