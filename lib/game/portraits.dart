import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../core/look/wardrobe.dart';
import 'palette.dart';

/// Portraits (plan Z4 §5.4): the built-in cast from `assets/avatar/cast/` and the
/// player's own face imported from Avatar, kept only in the app's folder on the device.
abstract final class Portraits {
  static String asset(String slug) => 'assets/avatar/cast/$slug.jpg';

  static String? _dir;

  /// Bumped when the own face changes, so pictures of it reload.
  static final ValueNotifier<int> ownVersion = ValueNotifier(0);

  /// Finds the app's folder for the own face; call once at start.
  static Future<void> init() async {
    try {
      _dir = (await getApplicationSupportDirectory()).path;
    } catch (_) {
      _dir = null; // No folder (tests): the own face cannot be kept.
    }
  }

  static File? get ownFile => _dir == null ? null : File('$_dir/own_face.img');

  /// Keeps [bytes] (PNG or JPEG) as the own face.
  static Future<bool> saveOwn(List<int> bytes) async {
    final f = ownFile;
    if (f == null) return false;
    await f.writeAsBytes(bytes, flush: true);
    await FileImage(f).evict();
    _images.remove(Wardrobe.ownFace);
    ownVersion.value++;
    return true;
  }

  /// The picture for face [id], or null for none.
  static ImageProvider? provider(String id) {
    if (id.isEmpty) return null;
    if (id == Wardrobe.ownFace) {
      final f = ownFile;
      return f != null && f.existsSync() ? FileImage(f) : null;
    }
    return AssetImage(asset(id));
  }

  static final Map<String, ui.Image?> _images = {};

  /// The decoded picture for drawing on a canvas, or null until it has loaded.
  static ui.Image? image(String id) {
    if (_images.containsKey(id)) return _images[id];
    _images[id] = null;
    final p = provider(id);
    if (p == null) return null;
    final stream = p.resolve(ImageConfiguration.empty);
    late final ImageStreamListener l;
    l = ImageStreamListener((info, _) {
      _images[id] = info.image;
      stream.removeListener(l);
    }, onError: (_, _) => stream.removeListener(l));
    stream.addListener(l);
    return null;
  }
}

/// A portrait in a rounded square; a dim silhouette when there is none.
class Portrait extends StatelessWidget {
  const Portrait(this.id, {super.key, this.size = 40, this.radius = 6});

  final String id;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: Portraits.ownVersion,
    builder: (context, _, _) {
      final p = Portraits.provider(id);
      return ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Container(
          width: size,
          height: size,
          color: const Color(0xFF1E1F24),
          child: p == null
              ? Icon(Icons.person, size: size * 0.8, color: Palette.muted)
              : Image(image: p, width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true),
        ),
      );
    },
  );
}
