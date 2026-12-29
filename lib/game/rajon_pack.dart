import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';

import '../core/look/recipe.dart';

/// An Avatar game pack (`.rajon`, plan Z4 §5.4): a zip with `rajon.json` (format 1: name
/// and look) and a portrait of 512 px. The portrait may show a real face, so it stays on
/// the device; only the recipe may ever leave it.
class RajonPack {
  const RajonPack(this.name, this.recipe, this.portrait);

  final String name;
  final Recipe recipe;
  final Uint8List portrait;

  /// Largest pack read, so a wrong file cannot fill the memory.
  static const int maxBytes = 8 << 20;

  /// Reads a pack, or null when [bytes] is not one.
  static RajonPack? decode(Uint8List bytes) {
    if (bytes.length > maxBytes) return null;
    try {
      final zip = ZipDecoder().decodeBytes(bytes);
      final meta = zip.findFile('rajon.json');
      if (meta == null) return null;
      final json = jsonDecode(utf8.decode(meta.content));
      if (json is! Map || json['format'] != 1 || json['attrs'] is! Map) return null;
      final pic = zip.findFile(json['portrait'] is String ? json['portrait'] as String : 'portrait.png');
      if (pic == null || pic.size > maxBytes) return null;
      final png = Uint8List.fromList(pic.content);
      if (!_isPicture(png)) return null;
      final name = json['name'];
      return RajonPack(name is String ? name.trim() : '', Recipe.fromJson(json), png);
    } catch (_) {
      return null;
    }
  }

  static bool _isPicture(Uint8List b) =>
      (b.length > 8 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) ||
      (b.length > 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF);
}
