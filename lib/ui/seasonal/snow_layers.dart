import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_bank.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_ledge.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_palette.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';

const double _cell = 24;
const double _frontDepth = 0.86;
const double _softBelow = 0.5;
const double _roundBelow = 0.74;
const double _sizeShare = 2.9;
const double _frontOpacity = 0.92;
const double _frontOverWords = 0.08;
const double _backOverWords = 0.3;
const double _wordGap = 6;
const double _wordGapSoftness = 2;
const double _farDriftReach = 50;
const double _groundSampleStep = 3;

typedef _FlakeDot = ({Offset at, double radius, bool soft});

final List<List<_FlakeDot>> _flakeSprites = [
  const [(at: Offset(0.5, 0.5), radius: 0.5, soft: true)],
  const [(at: Offset(0.5, 0.5), radius: 0.3, soft: false)],
  [
    for (var petal = 0; petal < 5; petal++)
      (
        at:
            const Offset(0.5, 0.5) +
            Offset.fromDirection(petal * 2 * pi / 5 + 0.4, 0.17),
        radius: 0.22,
        soft: true,
      ),
    const (at: Offset(0.5, 0.5), radius: 0.24, soft: true),
  ],
];

const double _softMiddle = 0.45;
const double _softMiddleAlpha = 0.55;
const double _edgeBlur = 0.04;
const double _blurReach = 2 * _edgeBlur;

double _coverageOf(_FlakeDot dot, Offset at) {
  final distance = (at - dot.at).distance;
  if (!dot.soft) {
    final rim = (dot.radius + _blurReach - distance) / (2 * _blurReach);
    final inside = rim.clamp(0.0, 1.0);
    return inside * inside * (3 - 2 * inside);
  }
  final share = distance / dot.radius;
  if (share >= 1) {
    return 0;
  }
  return share < _softMiddle
      ? 1 - (1 - _softMiddleAlpha) * share / _softMiddle
      : _softMiddleAlpha * (1 - share) / (1 - _softMiddle);
}

final class FlakeAtlas {
  FlakeAtlas._(this.image, this.cell, this.palette, this.pixelRatio);

  factory FlakeAtlas.build(SnowPalette palette, double pixelRatio) {
    final side = (_cell * pixelRatio).ceil();
    final image = ui.ImageFilter.isShaderFilterSupported
        ? ui.decodeImageFromPixelsSync(
            pixelsOf(palette, side),
            side * _flakeSprites.length,
            side * 2,
            ui.PixelFormat.rgba8888,
          )
        : _draw(palette, side);
    return FlakeAtlas._(image, side.toDouble(), palette, pixelRatio);
  }

  final ui.Image image;
  final double cell;
  final SnowPalette palette;
  final double pixelRatio;

  bool suits(SnowPalette palette, double pixelRatio) =>
      palette == this.palette && pixelRatio == this.pixelRatio;

  void dispose() => image.dispose();

  @visibleForTesting
  static Uint8List pixelsOf(SnowPalette palette, int side) {
    final width = side * _flakeSprites.length;
    final pixels = Uint8List(width * side * 2 * 4);
    for (final (row, color) in [palette.flake, palette.tintedFlake].indexed) {
      for (final (kind, dots) in _flakeSprites.indexed) {
        for (var y = 0; y < side; y++) {
          for (var x = 0; x < side; x++) {
            final at = Offset(x + 0.5, y + 0.5) / side.toDouble();
            final clear = dots.fold(
              1.0,
              (left, dot) => left * (1 - color.a * _coverageOf(dot, at)),
            );
            final alpha = (1 - clear) * 255;
            final pixel = ((row * side + y) * width + kind * side + x) * 4;
            pixels[pixel] = (color.r * alpha).round();
            pixels[pixel + 1] = (color.g * alpha).round();
            pixels[pixel + 2] = (color.b * alpha).round();
            pixels[pixel + 3] = alpha.round();
          }
        }
      }
    }
    return pixels;
  }

  static ui.Image _draw(SnowPalette palette, int side) {
    final cell = side.toDouble();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    for (final (row, color) in [palette.flake, palette.tintedFlake].indexed) {
      for (final (kind, dots) in _flakeSprites.indexed) {
        for (final dot in dots) {
          final centre = (dot.at + Offset(kind.toDouble(), row.toDouble()));
          _drawDot(canvas, centre * cell, dot.radius * cell, cell, color, dot);
        }
      }
    }
    final picture = recorder.endRecording();
    final image = picture.toImageSync(side * _flakeSprites.length, side * 2);
    picture.dispose();
    return image;
  }

  static void _drawDot(
    Canvas canvas,
    Offset centre,
    double radius,
    double cell,
    Color color,
    _FlakeDot dot,
  ) {
    final paint = dot.soft
        ? (Paint()
            ..shader = ui.Gradient.radial(
              centre,
              radius,
              [
                color,
                color.withValues(alpha: color.a * _softMiddleAlpha),
                color.withValues(alpha: 0),
              ],
              const [0, _softMiddle, 1],
            ))
        : (Paint()
            ..color = color
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, cell * _edgeBlur));
    canvas.drawCircle(centre, radius, paint);
  }
}

final class FlakeBuffers {
  FlakeBuffers(int capacity)
    : transforms = Float32List(capacity * 4),
      rects = Float32List(capacity * 4),
      colors = Int32List(capacity);

  final Float32List transforms;
  final Float32List rects;
  final Int32List colors;
}

bool _overWords(List<Rect> words, double x, double y) {
  for (final box in words) {
    if (box.contains(Offset(x, y))) {
      return true;
    }
  }
  return false;
}

void _paintFlakes(
  Canvas canvas,
  SnowScene scene,
  FlakeAtlas atlas,
  FlakeBuffers buffers, {
  required bool front,
}) {
  final flakes = scene.flakes;
  final xs = flakes.x;
  final ys = flakes.y;
  final depths = flakes.depth;
  final radii = flakes.radius;
  final opacities = flakes.opacity;
  final turns = flakes.turn;
  final tints = flakes.tint;
  final natural = scene.naturalCount;
  final words = scene.words;
  final cell = atlas.cell;
  final half = cell / 2;
  var count = 0;
  for (var i = 0; i < xs.length; i++) {
    final shown = opacities[i];
    if (shown <= 0) {
      continue;
    }
    final d = depths[i];
    final loose = i >= natural;
    final inFront = loose || d > _frontDepth;
    if (inFront != front) {
      continue;
    }
    final fade = (shown / (0.55 + 0.45 * d)).clamp(0.0, 1.0);
    var alpha = (front ? _frontOpacity : 0.26 + 0.6 * d) * fade;
    if (words.isNotEmpty && _overWords(words, xs[i], ys[i])) {
      alpha *= front ? _frontOverWords : _backOverWords;
    }
    if (alpha <= 0.004) {
      continue;
    }
    final kind = d < _softBelow ? 0 : (d < _roundBelow ? 1 : 2);
    final rotation = kind == 2 ? turns[i] : 0.0;
    final scale = radii[i] * _sizeShare / cell;
    final scos = scale * cos(rotation);
    final ssin = scale * sin(rotation);
    final t = count * 4;
    buffers.transforms[t] = scos;
    buffers.transforms[t + 1] = ssin;
    buffers.transforms[t + 2] = xs[i] - scos * half + ssin * half;
    buffers.transforms[t + 3] = ys[i] - ssin * half - scos * half;
    final row = tints[i] == 1 ? cell : 0.0;
    buffers.rects[t] = kind * cell;
    buffers.rects[t + 1] = row;
    buffers.rects[t + 2] = kind * cell + cell;
    buffers.rects[t + 3] = row + cell;
    buffers.colors[count] =
        ((alpha * 255).round().clamp(0, 255) << 24) | 0x00FFFFFF;
    count++;
  }
  if (count == 0) {
    return;
  }
  canvas.drawRawAtlas(
    atlas.image,
    Float32List.sublistView(buffers.transforms, 0, count * 4),
    Float32List.sublistView(buffers.rects, 0, count * 4),
    Int32List.sublistView(buffers.colors, 0, count),
    BlendMode.modulate,
    null,
    Paint()..filterQuality = FilterQuality.low,
  );
}

List<Rect> _wordsReaching(List<Rect> text, double top) => [
  for (final box in text)
    if (box.bottom + _wordGap > top) box,
];

void _paintClearOfWords(
  Canvas canvas,
  Rect area,
  List<Rect> words,
  void Function() paint,
) {
  if (words.isEmpty) {
    paint();
    return;
  }
  canvas.saveLayer(area, Paint());
  paint();
  final clear = Paint()
    ..blendMode = BlendMode.dstOut
    ..maskFilter = const MaskFilter.blur(BlurStyle.normal, _wordGapSoftness);
  for (final box in words) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        box.inflate(_wordGap),
        const Radius.circular(_wordGap),
      ),
      clear,
    );
  }
  canvas.restore();
}

class ClearOfWordsClipper extends CustomClipper<Path> {
  ClearOfWordsClipper(this.scene) : super(reclip: scene.wordsMoved);

  final SnowScene scene;

  @override
  Path getClip(Size size) {
    final whole = Path()..addRect(Offset.zero & size);
    final text = scene.text;
    if (text.isEmpty) {
      return whole;
    }
    final words = Path();
    for (final box in text) {
      words.addRRect(
        RRect.fromRectAndRadius(
          box.inflate(_wordGap),
          const Radius.circular(_wordGap),
        ),
      );
    }
    return Path.combine(PathOperation.difference, whole, words);
  }

  @override
  bool shouldReclip(ClearOfWordsClipper oldClipper) =>
      !identical(oldClipper.scene, scene);
}

double _groundTop(SnowBank bank, Size size) {
  var deepest = 0.0;
  for (var x = 0.0; x <= bank.width; x += _groundSampleStep) {
    deepest = max(deepest, bank.depthAt(x));
  }
  return size.height - deepest;
}

void _paintFarDrift(Canvas canvas, Size size, SnowPalette palette) {
  final path = Path()..moveTo(0, size.height);
  const step = 16.0;
  for (var x = 0.0; x <= size.width + step; x += step) {
    final y =
        size.height -
        30 -
        9 * sin(x * 0.0061 + 0.8) -
        6 * sin(x * 0.0173 + 2.1);
    path.lineTo(x, y);
  }
  path
    ..lineTo(size.width, size.height)
    ..close();
  canvas.drawPath(path, Paint()..color = palette.farDrift);
}

class BackSnowPainter extends CustomPainter {
  BackSnowPainter({
    required this.scene,
    required this.atlas,
    required this.buffers,
    required this.palette,
  }) : super(repaint: Listenable.merge([scene.air, scene.wordsMoved]));

  final SnowScene scene;
  final FlakeAtlas atlas;
  final FlakeBuffers buffers;
  final SnowPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height - _farDriftReach;
    _paintClearOfWords(
      canvas,
      Rect.fromLTRB(0, top, size.width, size.height),
      _wordsReaching(scene.text, top),
      () => _paintFarDrift(canvas, size, palette),
    );
    _paintFlakes(canvas, scene, atlas, buffers, front: false);
  }

  @override
  bool shouldRepaint(BackSnowPainter oldDelegate) =>
      !identical(oldDelegate.scene, scene) ||
      !identical(oldDelegate.atlas, atlas) ||
      oldDelegate.palette != palette;
}

class GroundSnowPainter extends CustomPainter {
  GroundSnowPainter({required this.scene, required this.palette})
    : super(repaint: Listenable.merge([scene.groundChanges, scene.wordsMoved]));

  final SnowScene scene;
  final SnowPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    _paintClearOfWords(
      canvas,
      Offset.zero & size,
      _wordsReaching(scene.text, _groundTop(scene.ground, size)),
      () => paintSnowBank(
        canvas,
        scene.ground,
        palette: palette,
        capLift: groundCapLift,
        offset: Offset(0, size.height),
      ),
    );
  }

  @override
  bool shouldRepaint(GroundSnowPainter oldDelegate) =>
      !identical(oldDelegate.scene, scene) || oldDelegate.palette != palette;
}

class FrontSnowPainter extends CustomPainter {
  FrontSnowPainter({
    required this.scene,
    required this.atlas,
    required this.buffers,
    required this.palette,
  }) : super(repaint: Listenable.merge([scene.air, scene.wordsMoved]));

  final SnowScene scene;
  final FlakeAtlas atlas;
  final FlakeBuffers buffers;
  final SnowPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    _paintFlakes(canvas, scene, atlas, buffers, front: true);
    for (final ball in scene.balls) {
      _paintBall(canvas, Offset(ball.x, ball.y), ball.radius);
    }
    final grip = scene.grip;
    final at = scene.gripAt;
    if (grip != null && at != null) {
      _paintBall(canvas, at, grip.radius);
    }
    for (final splat in scene.splats) {
      _paintSplat(canvas, splat);
    }
  }

  void _paintBall(Canvas canvas, Offset at, double radius) {
    canvas
      ..drawCircle(at, radius, Paint()..color = palette.shade)
      ..drawCircle(
        at - Offset(radius * 0.18, radius * 0.18),
        radius * 0.8,
        Paint()..color = palette.cap,
      );
  }

  void _paintSplat(Canvas canvas, SnowSplat splat) {
    final opacity = splat.opacity;
    if (opacity <= 0) {
      return;
    }
    final centre = Offset(splat.x, splat.y);
    const radius = SnowSplat.radius;
    canvas.saveLayer(
      Rect.fromCircle(center: centre, radius: radius * 1.4),
      Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: opacity),
    );
    final soft = Paint()
      ..color = palette.cap
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    canvas.drawCircle(centre, radius * 0.62, soft);
    for (var k = 0; k < 5; k++) {
      final angle = k * 2 * pi / 5 - pi / 2 + 0.3;
      final lobe = centre + Offset(cos(angle), sin(angle)) * radius * 0.5;
      canvas.drawCircle(lobe, radius * (0.34 + 0.06 * (k % 2)), soft);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(FrontSnowPainter oldDelegate) =>
      !identical(oldDelegate.scene, scene) ||
      !identical(oldDelegate.atlas, atlas) ||
      oldDelegate.palette != palette;
}
