import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_figure.dart';
import 'package:swiftie_quiz/domain/models/era.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figure_art.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_palette.dart';
import 'package:swiftie_quiz/ui/theme/app_motion.dart';

export 'package:swiftie_quiz/domain/engine/snow/snow_figure.dart'
    show SnowFigure;

enum SnowFigureKind { snowMisu }

enum SnowPieceMotion { pop, drop }

const double _viewLeft = -8;
const double _viewWidth = 104;
const double _viewHeight = 128;
const double _heightShare = 113 / 145;
const double _leanTop = 9;
const double _leanBottom = 78;
const double _hatTop = 9;
const double _hatBottom = 30;
const double _hatMiddle = 51.5;
const double _middleX = 43.5;

const List<Offset> _misuPieceCentres = [
  Offset(44, 41),
  Offset(43.5, 37),
  Offset(43.5, 45),
  Offset(50, 80),
];

const List<SnowPieceMotion> _misuPieceMotions = [
  SnowPieceMotion.pop,
  SnowPieceMotion.pop,
  SnowPieceMotion.pop,
  SnowPieceMotion.drop,
];

String snowHex(Color color) {
  final argb = color.toARGB32();
  return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

Color snowEraColor(String eraKey) {
  for (final era in curatedEras) {
    if (era.key == eraKey) {
      return Color(era.placeholderArgb);
    }
  }
  throw ArgumentError.value(eraKey, 'eraKey', 'is no curated era');
}

SnowArtColors snowArtColorsOf(SnowPalette palette) {
  final edge = palette.edge;
  return SnowArtColors(
    cap: snowHex(palette.cap),
    shade: snowHex(palette.shade),
    edge: edge == null ? 'none' : snowHex(edge),
  );
}

class SnowPiece extends StatelessWidget {
  const SnowPiece({
    super.key,
    required this.motion,
    required this.shown,
    required this.centre,
    required this.dropBy,
    required this.child,
  });

  static const double fadeShare = 0.55;
  static const double smallestPop = 0.2;
  static const Curve popCurve = Cubic(0.34, 1.56, 0.64, 1);
  static const Curve dropCurve = Curves.easeOutCubic;
  static const double dropTurnDegrees = -8;

  final SnowPieceMotion motion;
  final double shown;
  final Alignment centre;
  final double dropBy;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final progress = shown.clamp(0.0, 1.0);
    if (progress == 0) {
      return const SizedBox.shrink();
    }
    if (progress == 1) {
      return child;
    }
    final opacity = (progress / fadeShare).clamp(0.0, 1.0);
    final transform = switch (motion) {
      SnowPieceMotion.pop => () {
        final scale =
            smallestPop + (1 - smallestPop) * popCurve.transform(progress);
        return Matrix4.diagonal3Values(scale, scale, 1);
      }(),
      SnowPieceMotion.drop => () {
        final left = 1 - dropCurve.transform(progress);
        return Matrix4.translationValues(0, -dropBy * left, 0)
          ..rotateZ(dropTurnDegrees * left * math.pi / 180);
      }(),
    };
    return Opacity(
      opacity: opacity,
      child: Transform(alignment: centre, transform: transform, child: child),
    );
  }
}

class _BottomClipper extends CustomClipper<Rect> {
  const _BottomClipper();

  static const double _reach = 1e5;

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-_reach, -_reach, size.width + _reach, size.height);

  @override
  bool shouldReclip(_BottomClipper oldClipper) => false;
}

Widget clippedAtBottom(Widget child) =>
    ClipRect(clipper: const _BottomClipper(), child: child);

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
  static const double sunkShare = 1.04;
  static const Curve riseCurve = Cubic(0.2, 0.9, 0.3, 1);
  static const double dropArtPixels = 18;

  final SnowFigureKind kind;
  final String eraKey;
  final SnowFigure figure;
  final double height;
  final double strength;

  static Size sizeOf(SnowFigureKind kind, double height) => switch (kind) {
    SnowFigureKind.snowMisu => Size(
      height * _heightShare * _viewWidth / _viewHeight,
      height * _heightShare,
    ),
  };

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
      snowEraColor(widget.eraKey),
    );
    final art = _artFor(snowArtColorsOf(palette));
    final size = SnowFigurePicture.sizeOf(widget.kind, widget.height);
    final figure = widget.figure;
    final reduced = AppMotion.reduced(context);
    final risen = reduced ? 1.0 : figure.risen;
    final strength = widget.strength.clamp(0.0, 1.0);
    final unit = size.height / _viewHeight;

    Alignment pivot(double x, double y) => Alignment(
      2 * (x - _viewLeft) / _viewWidth - 1,
      2 * y / _viewHeight - 1,
    );

    Widget picture(String svg) => SvgPicture.string(
      svg,
      width: size.width,
      height: size.height,
      excludeFromSemantics: true,
    );

    const leanPivotY =
        _leanBottom -
        SnowFigurePicture.leanPivotShare * (_leanBottom - _leanTop);
    const hatPivotY =
        _hatBottom - SnowFigurePicture.hatPivotShare * (_hatBottom - _hatTop);
    final hat = Transform.translate(
      offset: Offset(0, -figure.hop),
      child: Transform.rotate(
        angle: figure.hop * SnowFigurePicture.hatTurnPerPixel * math.pi / 180,
        alignment: pivot(_hatMiddle, hatPivotY),
        child: picture(art.hat),
      ),
    );
    final pieces = [
      for (var i = 0; i < art.pieces.length; i++)
        SnowPiece(
          motion: _misuPieceMotions[i],
          shown: reduced ? 1 : figure.pieceShown(i),
          centre: pivot(_misuPieceCentres[i].dx, _misuPieceCentres[i].dy),
          dropBy: SnowFigurePicture.dropArtPixels * unit,
          child: picture(art.pieces[i]),
        ),
    ];
    final whole = Stack(
      clipBehavior: Clip.none,
      children: [
        picture(art.base),
        Transform.rotate(
          angle: figure.angle * math.pi / 180,
          alignment: pivot(_middleX, leanPivotY),
          child: Stack(
            clipBehavior: Clip.none,
            children: [picture(art.middle), ...pieces, hat],
          ),
        ),
      ],
    );
    final sunk =
        (1 - SnowFigurePicture.riseCurve.transform(risen.clamp(0.0, 1.0))) *
        SnowFigurePicture.sunkShare *
        size.height;
    final rising = sunk > 0
        ? clippedAtBottom(
            Transform.translate(offset: Offset(0, sunk), child: whole),
          )
        : whole;
    final melted = strength < 1
        ? Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.diagonal3Values(
              1 + 0.2 * (1 - strength),
              0.55 + 0.45 * strength,
              1,
            ),
            child: rising,
          )
        : rising;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: SizedBox.fromSize(size: size, child: melted),
      ),
    );
  }
}
