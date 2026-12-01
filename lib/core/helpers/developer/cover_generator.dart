import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:openreads/core/helpers/helpers.dart';
import 'package:openreads/model/generated_cover.dart';

class CoverGenerator {
  static const _poolSize = 32;
  static const _width = 200;
  static const _height = 300;

  static List<GeneratedCover>? _pool;

  // covers are reused from a small pool, so thousands of books stay quick
  static Future<List<GeneratedCover>> getPool() async {
    if (_pool != null) return _pool!;

    final images = await compute(_encodeCovers, _poolSize);
    final pool = List<GeneratedCover>.empty(growable: true);

    for (final bytes in images) {
      pool.add(GeneratedCover(
        bytes: bytes,
        blurHash: await createBlurHash(bytes),
      ));
    }

    _pool = pool;
    return pool;
  }

  static List<Uint8List> _encodeCovers(int count) {
    final random = Random();

    return List<Uint8List>.generate(count, (_) => _encodeCover(random));
  }

  static Uint8List _encodeCover(Random random) {
    final image = img.Image(width: _width, height: _height);
    img.fill(image, color: _randomColor(random));

    final shapes = 3 + random.nextInt(4);
    for (var i = 0; i < shapes; i++) {
      if (random.nextBool()) {
        img.fillCircle(
          image,
          x: random.nextInt(_width),
          y: random.nextInt(_height),
          radius: 15 + random.nextInt(60),
          color: _randomColor(random),
          antialias: true,
        );
      } else {
        final x = random.nextInt(_width);
        final y = random.nextInt(_height);

        img.fillRect(
          image,
          x1: x,
          y1: y,
          x2: x + 20 + random.nextInt(120),
          y2: y + 10 + random.nextInt(80),
          color: _randomColor(random),
        );
      }
    }

    // light band where a title would be, so covers look like books
    img.fillRect(
      image,
      x1: 16,
      y1: 40,
      x2: _width - 16,
      y2: 72,
      color: img.ColorRgb8(245, 245, 245),
    );

    return img.encodeJpg(image, quality: 75);
  }

  static img.Color _randomColor(Random random) {
    return img.ColorRgb8(
      random.nextInt(256),
      random.nextInt(256),
      random.nextInt(256),
    );
  }
}
