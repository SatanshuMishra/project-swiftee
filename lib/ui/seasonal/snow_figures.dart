import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_figure.dart';
import 'package:swiftie_quiz/domain/models/era.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figure_art.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_palette.dart';

export 'package:swiftie_quiz/domain/engine/snow/snow_figure.dart'
    show SnowFigure;

enum SnowFigureKind { snowman, snowMisu }

final class _FigureShape {
  const _FigureShape({
    required this.viewWidth,
    required this.viewHeight,
    required this.heightShare,
    required this.partBottoms,
    required this.leanTop,
    required this.hatTop,
    required this.hatBottom,
    required this.hatMiddle,
  });

  final double viewWidth;
  final double viewHeight;
  final double heightShare;
  final List<double> partBottoms;
  final double leanTop;
  final double hatTop;
  final double hatBottom;
  final double hatMiddle;

  double get leanBottom => partBottoms[1];
}

const _snowman = _FigureShape(
  viewWidth: 122,
  viewHeight: 192,
  heightShare: 1,
  partBottoms: [191, 127, 78.5, 115],
  leanTop: 18,
  hatTop: 18,
  hatBottom: 53,
  hatMiddle: 60,
);

const _snowMisu = _FigureShape(
  viewWidth: 104,
  viewHeight: 128,
  heightShare: 113 / 145,
  partBottoms: [126, 78, 53, 104],
  leanTop: 9,
  hatTop: 9,
  hatBottom: 30,
  hatMiddle: 51.5,
);

_FigureShape _shapeOf(SnowFigureKind kind) => switch (kind) {
  SnowFigureKind.snowman => _snowman,
  SnowFigureKind.snowMisu => _snowMisu,
};

String _hex(Color color) {
  final argb = color.toARGB32();
  return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

Color _eraColor(String eraKey) {
  for (final era in curatedEras) {
    if (era.key == eraKey) {
      return Color(era.placeholderArgb);
    }
  }
  throw ArgumentError.value(eraKey, 'eraKey', 'is no curated era');
}

class SnowFigurePicture extends StatefulWidget {
  const SnowFigurePicture({
    super.key,
    required this.kind,
    required this.eraKey,
    required this.figure,
    required this.height,
    this.strength = 1,
  });

  static const double hatTurnPerPixel = 0.25;
  static const double leanPivotShare = 0.08;
  static const double hatPivotShare = 0.1;
  static const double smallestBuilt = 0.35;
  static const double moundShare = 1 / 6;

  final SnowFigureKind kind;
  final String eraKey;
  final SnowFigure figure;
  final double height;
  final double strength;

  static Size sizeOf(SnowFigureKind kind, double height) {
    final shape = _shapeOf(kind);
    final drawn = height * shape.heightShare;
    return Size(drawn * shape.viewWidth / shape.viewHeight, drawn);
  }

  @override
  State<SnowFigurePicture> createState() => _SnowFigurePictureState();
}

class _SnowFigurePictureState extends State<SnowFigurePicture> {
  SnowFigureKind? _kind;
  String? _eraKey;
  SnowArtColors? _colors;
  SnowFigureArt? _art;

  SnowFigureArt _artFor(SnowArtColors colors) {
    final art = _art;
    if (art != null &&
        _kind == widget.kind &&
        _eraKey == widget.eraKey &&
        _colors == colors) {
      return art;
    }
    final next = switch (widget.kind) {
      SnowFigureKind.snowman => snowmanArt(widget.eraKey, colors),
      SnowFigureKind.snowMisu => snowMisuArt(widget.eraKey, colors),
    };
    _kind = widget.kind;
    _eraKey = widget.eraKey;
    _colors = colors;
    _art = next;
    return next;
  }

  @override
  Widget build(BuildContext context) {
    final palette = SnowPalette.of(
      Theme.of(context).brightness,
      _eraColor(widget.eraKey),
    );
    final edge = palette.edge;
    final art = _artFor(
      SnowArtColors(
        cap: _hex(palette.cap),
        shade: _hex(palette.shade),
        edge: edge == null ? 'none' : _hex(edge),
      ),
    );
    final shape = _shapeOf(widget.kind);
    final size = SnowFigurePicture.sizeOf(widget.kind, widget.height);
    final figure = widget.figure;
    final built = figure.built.clamp(0.0, 1.0);
    final strength = widget.strength.clamp(0.0, 1.0);

    Alignment pivot(double x, double y) => Alignment(
      2 *
              (x - (widget.kind == SnowFigureKind.snowMisu ? -8 : 0)) /
              shape.viewWidth -
          1,
      2 * y / shape.viewHeight - 1,
    );

    Widget picture(String svg) => SvgPicture.string(
      svg,
      width: size.width,
      height: size.height,
      excludeFromSemantics: true,
    );

    Widget part(int index, Widget child) {
      final u = (built * 4 - index).clamp(0.0, 1.0);
      if (u == 0) {
        return const SizedBox.shrink();
      }
      final eased = 1 - math.pow(1 - u, 3).toDouble();
      final middleX = widget.kind == SnowFigureKind.snowMisu ? 43.5 : 60.0;
      return Transform.scale(
        scale:
            SnowFigurePicture.smallestBuilt +
            (1 - SnowFigurePicture.smallestBuilt) * eased,
        alignment: pivot(middleX, shape.partBottoms[index]),
        child: child,
      );
    }

    final leanPivotY =
        shape.leanBottom -
        SnowFigurePicture.leanPivotShare * (shape.leanBottom - shape.leanTop);
    final hatPivotY =
        shape.hatBottom -
        SnowFigurePicture.hatPivotShare * (shape.hatBottom - shape.hatTop);
    final hat = Transform.translate(
      offset: Offset(0, -figure.hop),
      child: Transform.rotate(
        angle: figure.hop * SnowFigurePicture.hatTurnPerPixel * math.pi / 180,
        alignment: pivot(shape.hatMiddle, hatPivotY),
        child: picture(art.hat),
      ),
    );
    final middleX = widget.kind == SnowFigureKind.snowMisu ? 43.5 : 60.0;
    final figureStack = Stack(
      clipBehavior: Clip.none,
      children: [
        if (built < 1)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: size.height * SnowFigurePicture.moundShare * (1 - built),
            child: CustomPaint(painter: _MoundPainter(palette: palette)),
          ),
        part(0, picture(art.base)),
        Transform.rotate(
          angle: figure.angle * math.pi / 180,
          alignment: pivot(middleX, leanPivotY),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              part(1, picture(art.middle)),
              part(2, picture(art.head)),
              part(
                3,
                Stack(
                  clipBehavior: Clip.none,
                  children: [picture(art.fit), hat],
                ),
              ),
            ],
          ),
        ),
      ],
    );
    final melted = strength < 1
        ? Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.diagonal3Values(
              1 + 0.2 * (1 - strength),
              0.55 + 0.45 * strength,
              1,
            ),
            child: figureStack,
          )
        : figureStack;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: SizedBox.fromSize(size: size, child: melted),
      ),
    );
  }
}

class _MoundPainter extends CustomPainter {
  const _MoundPainter({required this.palette});

  final SnowPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.height <= 0 || size.width <= 0) {
      return;
    }
    final heap = Path()
      ..moveTo(0, size.height)
      ..quadraticBezierTo(size.width * 0.12, 0, size.width / 2, 0)
      ..quadraticBezierTo(size.width * 0.88, 0, size.width, size.height)
      ..close();
    canvas.drawPath(heap, Paint()..color = palette.shade);
    final top = Path()
      ..moveTo(size.width * 0.06, size.height * 0.8)
      ..quadraticBezierTo(
        size.width * 0.16,
        size.height * 0.02,
        size.width / 2,
        size.height * 0.02,
      )
      ..quadraticBezierTo(
        size.width * 0.84,
        size.height * 0.02,
        size.width * 0.94,
        size.height * 0.8,
      )
      ..close();
    canvas.drawPath(top, Paint()..color = palette.cap);
  }

  @override
  bool shouldRepaint(_MoundPainter oldDelegate) =>
      oldDelegate.palette != palette;
}
