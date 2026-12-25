import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_yard.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figure_art.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figures.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_palette.dart';
import 'package:swiftie_quiz/ui/theme/app_motion.dart';

const double _stackedShare = 0.42;
const double _artPixel = 1 / snowmanArtUnit;

Offset _art(double x, double y) =>
    Offset((x - 60) * _artPixel, (y - 58) * _artPixel);

final List<Offset> _pieceCentres = [
  _art(60, 54),
  _art(66.5, 60.8),
  _art(59.5, 69.7),
  _art(60.5, 87),
  _art(60, 103.5),
  _art(60, 85),
  _art(15, 70),
  _art(60, 38),
];

final Offset _cardiganCentre = _art(60, 98.5);

const int _faceAndBodyPieces = 5;
const int _piecesOfTwoBalls = 5;
const int _piecesOfThreeBalls = 8;

class SnowmanPicture extends StatelessWidget {
  const SnowmanPicture({
    super.key,
    required this.pile,
    required this.eraKey,
    this.scale = 1,
    this.strength = 1,
  });

  static const double firstPieceAfter = 0.3;
  static const double pieceEvery = 0.09;
  static const double popSeconds = 0.26;
  static const double dropSeconds = 0.44;
  static const double squashSeconds = 0.36;
  static const double squashedShare = 0.8;
  static const double springShare = 1.05;
  static const double springAt = 0.55;
  static const double sinkPixels = 46;

  final SnowPile pile;
  final String eraKey;
  final double scale;
  final double strength;

  static Size sizeOf(SnowPile pile, double scale) =>
      Size(2 * _sorted(pile).first * scale, pile.height * scale);

  static List<double> _sorted(SnowPile pile) {
    if (pile.balls.isEmpty) {
      throw ArgumentError.value(pile, 'pile', 'holds no ball');
    }
    return [...pile.balls]..sort((a, b) => b.compareTo(a));
  }

  static double pieceShown(int index, double sinceLanded) {
    if (index < 0 || index >= _piecesOfThreeBalls) {
      throw RangeError.range(index, 0, _piecesOfThreeBalls - 1, 'index');
    }
    final starts = firstPieceAfter + index * pieceEvery;
    final lasts = index < _faceAndBodyPieces ? popSeconds : dropSeconds;
    if (sinceLanded >= starts + lasts) {
      return 1;
    }
    return ((sinceLanded - starts) / lasts).clamp(0.0, 1.0);
  }

  static double squashOf(double sinceLanded) {
    if (sinceLanded >= squashSeconds) {
      return 1;
    }
    final u = (sinceLanded / squashSeconds).clamp(0.0, 1.0);
    if (u <= springAt) {
      return squashedShare +
          (springShare - squashedShare) *
              Curves.easeOutQuad.transform(u / springAt);
    }
    return springShare -
        (springShare - 1) *
            Curves.easeInOut.transform((u - springAt) / (1 - springAt));
  }

  @override
  Widget build(BuildContext context) {
    final palette = SnowPalette.of(
      Theme.of(context).brightness,
      snowEraColor(eraKey),
    );
    final reduced = AppMotion.reduced(context);
    final size = sizeOf(pile, scale);
    final radii = [for (final ball in _sorted(pile)) ball * scale];
    final squash = reduced ? 1.0 : squashOf(pile.sinceLanded);
    final balls = <Rect>[];
    var centreFromBottom = 0.0;
    for (var i = 0; i < radii.length; i++) {
      final r = radii[i];
      centreFromBottom = i == 0
          ? r
          : centreFromBottom + radii[i - 1] + (1 - _stackedShare) * r;
      final bottom = size.height - (centreFromBottom - r);
      final tall = i == radii.length - 1 ? 2 * r * squash : 2 * r;
      balls.add(
        Rect.fromLTRB(
          size.width / 2 - r,
          bottom - tall,
          size.width / 2 + r,
          bottom,
        ),
      );
    }
    final pieceCount = switch (radii.length) {
      1 => 0,
      2 => _piecesOfTwoBalls,
      _ => _piecesOfThreeBalls,
    };
    final children = <Widget>[
      Positioned.fill(
        child: CustomPaint(
          painter: _BallsPainter(
            palette: palette,
            balls: List.unmodifiable(balls),
          ),
        ),
      ),
    ];
    if (pieceCount > 0) {
      final art = snowmanPieces(eraKey, snowArtColorsOf(palette));
      final pieces = art.pieces;
      final top = balls.last;
      final below = balls[balls.length - 2];
      final topUnit = top.width / 2;
      final belowUnit = below.width / 2 / snowmanBelowRadius;
      final topOrigin = top.center;
      final belowOrigin =
          below.center - Offset(0, snowmanBelowCentre * belowUnit);
      for (var i = 0; i < pieceCount; i++) {
        final svg = pieces[i];
        if (svg.isEmpty) {
          continue;
        }
        final onBelow = i == 3 || i == 4 || i == 6 || (i == 5 && art.cardigan);
        final unit = onBelow ? belowUnit : topUnit;
        final origin = onBelow ? belowOrigin : topOrigin;
        final centre = i == 5 && art.cardigan
            ? _cardiganCentre
            : _pieceCentres[i];
        children.add(
          Positioned(
            left: origin.dx + snowmanPieceLeft * unit,
            top: origin.dy + snowmanPieceTop * unit,
            width: snowmanPieceWidth * unit,
            height: snowmanPieceHeight * unit,
            child: SnowPiece(
              motion: i < _faceAndBodyPieces
                  ? SnowPieceMotion.pop
                  : SnowPieceMotion.drop,
              shown: reduced ? 1 : pieceShown(i, pile.sinceLanded),
              centre: Alignment(
                2 * (centre.dx - snowmanPieceLeft) / snowmanPieceWidth - 1,
                2 * (centre.dy - snowmanPieceTop) / snowmanPieceHeight - 1,
              ),
              dropBy: SnowFigurePicture.dropArtPixels * _artPixel * unit,
              child: SvgPicture.string(
                svg,
                width: snowmanPieceWidth * unit,
                height: snowmanPieceHeight * unit,
                excludeFromSemantics: true,
              ),
            ),
          ),
        );
      }
    }
    final leaving = (pile.leaving / SnowYard.leaveSeconds).clamp(0.0, 1.0);
    final firm = strength.clamp(0.0, 1.0);
    Widget drawn = Transform.rotate(
      angle: pile.sway * math.pi / 180,
      alignment: Alignment.bottomCenter,
      child: Stack(clipBehavior: Clip.none, children: children),
    );
    if (firm < 1) {
      drawn = Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.diagonal3Values(
          1 + 0.2 * (1 - firm),
          0.55 + 0.45 * firm,
          1,
        ),
        child: drawn,
      );
    }
    if (leaving > 0) {
      drawn = Opacity(
        opacity: 1 - leaving,
        child: clippedAtBottom(
          Transform.translate(
            offset: Offset(0, sinkPixels * leaving),
            child: drawn,
          ),
        ),
      );
    }
    return RepaintBoundary(
      child: ExcludeSemantics(
        child: IgnorePointer(
          child: SizedBox.fromSize(size: size, child: drawn),
        ),
      ),
    );
  }
}

class _BallsPainter extends CustomPainter {
  const _BallsPainter({required this.palette, required this.balls});

  static const double _litShift = 0.2;
  static const double _litShare = 0.98;

  final SnowPalette palette;
  final List<Rect> balls;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = Paint()..color = palette.shade;
    final cap = Paint()..color = palette.cap;
    final edgeColor = palette.edge;
    final edge = edgeColor == null
        ? null
        : (Paint()
            ..color = edgeColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = SnowPalette.edgeWidth);
    for (final ball in balls) {
      final outline = Path()..addOval(ball);
      canvas.drawPath(outline, shade);
      final lit = Rect.fromCenter(
        center: ball.center.translate(
          -_litShift * ball.width / 2,
          -_litShift * ball.height / 2,
        ),
        width: ball.width * _litShare,
        height: ball.height * _litShare,
      );
      canvas.save();
      canvas.clipPath(outline);
      canvas.drawOval(lit, cap);
      canvas.restore();
      if (edge != null) {
        canvas.drawPath(outline, edge);
      }
    }
  }

  @override
  bool shouldRepaint(_BallsPainter oldDelegate) {
    if (oldDelegate.palette != palette ||
        oldDelegate.balls.length != balls.length) {
      return true;
    }
    for (var i = 0; i < balls.length; i++) {
      if (oldDelegate.balls[i] != balls[i]) {
        return true;
      }
    }
    return false;
  }
}
