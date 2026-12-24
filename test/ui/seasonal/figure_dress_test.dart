import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_yard.dart';
import 'package:swiftie_quiz/domain/models/era.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figures.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_palette.dart';
import 'package:swiftie_quiz/ui/seasonal/snowman_picture.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

const _frame = Key('frame');
const double _misuHeight = 256;
const double _snowmanScale = 2;
const double _snowmanMargin = 90;
const double _yardWidth = 400;
const int _shownAtLeast = 4;
const int _drawnAlpha = 24;

const int _catEye = 0xFF6FA8DC;
const int _nose = 0xFFE97F6A;
const int _redScarf = 0xFFC23A35;
const int _tsScarf = 0xFF4F8A63;

final class _Drawn {
  const _Drawn(this.pixels, this.width, this.height);

  final Uint8List pixels;
  final int width;
  final int height;

  int _alphaAt(int x, int y) => pixels[(y * width + x) * 4 + 3];

  int get top {
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (_alphaAt(x, y) > _drawnAlpha) {
          return y;
        }
      }
    }
    return -1;
  }

  int get bottom {
    for (var y = height - 1; y >= 0; y--) {
      for (var x = 0; x < width; x++) {
        if (_alphaAt(x, y) > _drawnAlpha) {
          return y;
        }
      }
    }
    return -1;
  }

  int widthAt(int y) {
    var left = -1;
    var right = -1;
    for (var x = 0; x < width; x++) {
      if (_alphaAt(x, y) > _drawnAlpha) {
        if (left < 0) {
          left = x;
        }
        right = x;
      }
    }
    return left < 0 ? 0 : right - left + 1;
  }

  int get widest {
    var most = 0;
    for (var y = 0; y < height; y++) {
      most = math.max(most, widthAt(y));
    }
    return most;
  }

  bool shows(int argb) {
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    var count = 0;
    for (var i = 0; i < pixels.length; i += 4) {
      if (pixels[i + 3] == 255 &&
          pixels[i] == r &&
          pixels[i + 1] == g &&
          pixels[i + 2] == b) {
        count++;
        if (count >= _shownAtLeast) {
          return true;
        }
      }
    }
    return false;
  }

  bool onlySnow(SnowPalette palette) {
    final cap = palette.cap;
    final shade = palette.shade;
    bool between(int value, double first, double second) {
      final low = (math.min(first, second) * 255).round() - 3;
      final high = (math.max(first, second) * 255).round() + 3;
      return value >= low && value <= high;
    }

    var drawn = 0;
    for (var i = 0; i < pixels.length; i += 4) {
      if (pixels[i + 3] != 255) {
        continue;
      }
      drawn++;
      if (!between(pixels[i], cap.r, shade.r) ||
          !between(pixels[i + 1], cap.g, shade.g) ||
          !between(pixels[i + 2], cap.b, shade.b)) {
        return false;
      }
    }
    return drawn > 0;
  }
}

Future<_Drawn> _read(WidgetTester tester, Widget picture) async {
  tester.view.physicalSize = const Size(700, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.dark,
      themeAnimationDuration: Duration.zero,
      home: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(key: _frame, child: picture),
      ),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pump();
  expect(tester.takeException(), isNull);
  final element = tester.element(find.byKey(_frame));
  final drawn = await tester.runAsync(() async {
    final image = await captureImage(element);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final result = _Drawn(
      data!.buffer.asUint8List(),
      image.width,
      image.height,
    );
    image.dispose();
    return result;
  });
  return drawn!;
}

Future<_Drawn> _misu(WidgetTester tester, double seconds) => _read(
  tester,
  SnowFigurePicture(
    kind: SnowFigureKind.snowMisu,
    eraKey: 'red',
    figure: const SnowFigure().step(seconds),
    height: _misuHeight,
  ),
);

SnowPile _pile(List<double> balls, double sinceLanded) {
  var yard = const SnowYard();
  for (final radius in balls) {
    yard = yard.landed(x: _yardWidth / 2, radius: radius, width: _yardWidth);
  }
  final pile = yard.step(sinceLanded).piles.single;
  expect(pile.balls, balls);
  expect(pile.sinceLanded, sinceLanded);
  return pile;
}

Future<_Drawn> _snowman(
  WidgetTester tester,
  List<double> balls,
  double sinceLanded, {
  String eraKey = 'red',
}) => _read(
  tester,
  Padding(
    padding: const EdgeInsets.all(_snowmanMargin),
    child: SnowmanPicture(
      pile: _pile(balls, sinceLanded),
      eraKey: eraKey,
      scale: _snowmanScale,
    ),
  ),
);

SnowPalette _darkSnow(String eraKey) => SnowPalette.of(
  Brightness.dark,
  Color(curatedEras.firstWhere((era) => era.key == eraKey).placeholderArgb),
);

void main() {
  testWidgets('a figure is dressed only after it stands, one piece at a time', (
    tester,
  ) async {
    final misu = {
      for (final seconds in const [
        0.1,
        0.3,
        0.475,
        0.6,
        1.05,
        1.15,
        1.33,
        1.5,
        1.85,
        2.5,
      ])
        seconds: await _misu(tester, seconds),
    };
    final pictureHeight = misu[2.5]!.height;
    expect(
      misu[0.1]!.top,
      inInclusiveRange(pictureHeight * 0.45, pictureHeight * 0.75),
    );
    expect(
      (misu[0.475]!.top - misu[2.5]!.top).abs(),
      lessThanOrEqualTo(pictureHeight * 0.08),
    );
    final widths = [
      for (final seconds in const [0.3, 0.6, 2.5])
        misu[seconds]!.widthAt(misu[seconds]!.top + 12),
    ];
    expect(
      widths.reduce(math.max) - widths.reduce(math.min),
      lessThanOrEqualTo(2),
    );
    expect(misu[1.05]!.shows(_catEye), isFalse);
    expect(misu[1.05]!.shows(_redScarf), isFalse);
    expect(misu[1.15]!.shows(_catEye), isFalse);
    expect(misu[1.5]!.shows(_catEye), isTrue);
    expect(misu[1.33]!.shows(_redScarf), isFalse);
    expect(misu[1.85]!.shows(_redScarf), isTrue);

    final ball = {
      for (final seconds in const [0.0, 0.1, 0.2, 3.0])
        seconds: await _snowman(tester, const [34], seconds),
    };
    final widest = [for (final drawn in ball.values) drawn.widest];
    expect(
      widest.reduce(math.max) - widest.reduce(math.min),
      lessThanOrEqualTo(2),
    );
    final settled = ball[3.0]!;
    final ballHeight = settled.bottom - settled.top + 1;
    final squashedBy = ball[0.0]!.top - settled.top;
    expect(squashedBy, inInclusiveRange(ballHeight * 0.15, ballHeight * 0.25));
    expect(settled.shows(_nose), isFalse);
    expect(settled.shows(_redScarf), isFalse);
    expect(settled.shows(_tsScarf), isFalse);

    final two = {
      for (final seconds in const [0.2, 0.35, 0.75, 2.0])
        seconds: await _snowman(tester, const [34, 25], seconds),
    };
    expect(two[0.2]!.onlySnow(_darkSnow('red')), isTrue);
    expect(two[0.35]!.shows(_nose), isFalse);
    expect(two[0.75]!.shows(_nose), isTrue);
    expect(two[2.0]!.shows(_nose), isTrue);
    expect(two[2.0]!.shows(_redScarf), isFalse);
    expect(two[2.0]!.shows(_tsScarf), isFalse);

    final threeRed = await _snowman(tester, const [34, 25, 19], 3);
    expect(threeRed.shows(_nose), isTrue);
    expect(threeRed.shows(_redScarf), isTrue);
    expect(threeRed.shows(_tsScarf), isFalse);
    final threeTs = await _snowman(tester, const [34, 25, 19], 3, eraKey: 'ts');
    expect(threeTs.shows(_nose), isTrue);
    expect(threeTs.shows(_tsScarf), isTrue);
    expect(threeTs.shows(_redScarf), isFalse);
  });
}
