import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/models/era.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_yard.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figures.dart';
import 'package:swiftie_quiz/ui/seasonal/snowman_picture.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

const _frame = Key('frame');
const double _margin = 30;
const double _height = 145;
const double _snowmanScale = 1.6;
const double _yardWidth = 400;
const List<double> _threeBalls = [34, 25, 19];

const Map<String, int> _clothes = {
  'ts': 0xFF4F8A63,
  'fearless': 0xFFD9AE4A,
  'speaknow': 0xFF8E63A0,
  'red': 0xFFC23A35,
  '1989': 0xFF8CC4DE,
  'rep': 0xFF2B2626,
  'lover': 0xFFE9A3BE,
  'folklore': 0xFFEFE6D6,
  'evermore': 0xFFB5703A,
  'midnights': 0xFF5B5FA0,
  'ttpd': 0xFFF3EDE2,
  'showgirl': 0xFF3FA79B,
};

const int _nose = 0xFFE97F6A;
const int _catEye = 0xFF6FA8DC;

final class _Drawn {
  const _Drawn(this.pixels, this.width, this.height);

  final Uint8List pixels;
  final int width;
  final int height;

  int alphaAt(int x, int y) => pixels[(y * width + x) * 4 + 3];

  ({int top, int bottom}) get rows {
    var top = -1;
    var bottom = -1;
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (alphaAt(x, y) > 24) {
          if (top < 0) {
            top = y;
          }
          bottom = y;
          break;
        }
      }
    }
    return (top: top, bottom: bottom);
  }

  bool shows(int argb) {
    final r = (argb >> 16) & 0xFF;
    final g = (argb >> 8) & 0xFF;
    final b = argb & 0xFF;
    for (var i = 0; i < pixels.length; i += 4) {
      if (pixels[i + 3] == 255 &&
          (pixels[i] - r).abs() <= 2 &&
          (pixels[i + 1] - g).abs() <= 2 &&
          (pixels[i + 2] - b).abs() <= 2) {
        return true;
      }
    }
    return false;
  }
}

Future<_Drawn> _read(
  WidgetTester tester,
  Widget picture, {
  ThemeData? theme,
  bool reduced = false,
}) async {
  tester.view.physicalSize = const Size(400, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.dark,
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
        child: child!,
      ),
      home: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: _frame,
          child: Padding(
            padding: const EdgeInsets.all(_margin),
            child: picture,
          ),
        ),
      ),
    ),
  );
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 50)),
  );
  await tester.pump();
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

Future<_Drawn> _misu(
  WidgetTester tester, {
  required String eraKey,
  SnowFigure figure = const SnowFigure.standing(),
  double strength = 1,
  ThemeData? theme,
  bool reduced = false,
}) => _read(
  tester,
  SnowFigurePicture(
    kind: SnowFigureKind.snowMisu,
    eraKey: eraKey,
    figure: figure,
    height: _height,
    strength: strength,
  ),
  theme: theme,
  reduced: reduced,
);

SnowYard _built(List<double> balls) {
  var yard = const SnowYard();
  for (final radius in balls) {
    yard = yard.landed(x: _yardWidth / 2, radius: radius, width: _yardWidth);
  }
  return yard;
}

Future<_Drawn> _snowman(
  WidgetTester tester, {
  required String eraKey,
  required SnowPile pile,
  ThemeData? theme,
  bool reduced = false,
}) => _read(
  tester,
  SnowmanPicture(pile: pile, eraKey: eraKey, scale: _snowmanScale),
  theme: theme,
  reduced: reduced,
);

void main() {
  testWidgets('every era dresses the snow-Misu and a three-ball snowman', (
    tester,
  ) async {
    final dressed = _built(_threeBalls).step(3).piles.single;
    for (final theme in [AppTheme.dark, AppTheme.light]) {
      final snowmen = <Uint8List>[];
      for (final era in curatedEras) {
        final whole = await _misu(tester, eraKey: era.key, theme: theme);
        expect(tester.takeException(), isNull);
        final box = SnowFigurePicture.sizeOf(SnowFigureKind.snowMisu, _height);
        final rows = whole.rows;
        expect(rows.top, greaterThanOrEqualTo(0));
        expect(
          (rows.bottom + 1 - (_margin + box.height)).abs(),
          lessThanOrEqualTo(2),
          reason: '${era.key} snow-Misu floats above its ground',
        );
        final melted = await _misu(
          tester,
          eraKey: era.key,
          strength: 0.27,
          theme: theme,
        );
        final meltedRows = melted.rows;
        final share =
            (meltedRows.bottom - meltedRows.top) / (rows.bottom - rows.top);
        expect(share, inInclusiveRange(0.6, 0.75), reason: era.key);
        expect((meltedRows.bottom - rows.bottom).abs(), lessThanOrEqualTo(1));
        final scarf = era.key == 'folklore' ? 0xFFEFE6D6 : _clothes[era.key]!;
        for (final drawn in [whole, melted]) {
          expect(drawn.shows(scarf), isTrue, reason: era.key);
          expect(drawn.shows(_catEye), isTrue, reason: era.key);
        }
        final snowman = await _snowman(
          tester,
          eraKey: era.key,
          pile: dressed,
          theme: theme,
        );
        expect(tester.takeException(), isNull);
        final standing = SnowmanPicture.sizeOf(dressed, _snowmanScale);
        expect(
          (snowman.rows.bottom + 1 - (_margin + standing.height)).abs(),
          lessThanOrEqualTo(2),
          reason: '${era.key} snowman floats above its ground',
        );
        expect(snowman.shows(_clothes[era.key]!), isTrue, reason: era.key);
        expect(snowman.shows(_nose), isTrue, reason: era.key);
        snowmen.add(snowman.pixels);
      }
      for (var a = 0; a < snowmen.length; a++) {
        for (var b = a + 1; b < snowmen.length; b++) {
          expect(
            _same(snowmen[a], snowmen[b]),
            isFalse,
            reason: '${curatedEras[a].key} and ${curatedEras[b].key}',
          );
        }
      }
    }
  });

  testWidgets('reduced motion shows a rising snow-Misu and a new snowman '
      'complete', (tester) async {
    final rising = await _misu(
      tester,
      eraKey: 'red',
      figure: const SnowFigure(),
      reduced: true,
    );
    final complete = await _misu(tester, eraKey: 'red');
    expect(rising.rows, complete.rows);
    expect(rising.shows(_catEye), isTrue);
    expect(rising.shows(_clothes['red']!), isTrue);
    final landed = _built(_threeBalls).piles.single;
    expect(landed.sinceLanded, 0);
    final still = await _snowman(
      tester,
      eraKey: 'red',
      pile: landed,
      reduced: true,
    );
    final dressed = await _snowman(
      tester,
      eraKey: 'red',
      pile: _built(_threeBalls).step(3).piles.single,
    );
    expect(still.rows, dressed.rows);
    expect(_same(still.pixels, dressed.pixels), isTrue);
  });

  testWidgets('a knocked-down snowman sinks into the snow and fades', (
    tester,
  ) async {
    var yard = _built(const [34, 25]).step(3);
    final id = yard.piles.single.id;
    for (var hit = 0; hit < SnowYard.knockedDownAt; hit++) {
      yard = yard.struck(id, 300);
    }
    expect(yard.piles.single.standing, isFalse);
    final standing = await _snowman(
      tester,
      eraKey: 'red',
      pile: _built(const [34, 25]).step(3).piles.single,
    );
    final halfGone = yard.step(SnowYard.leaveSeconds / 2);
    final leaving = await _snowman(
      tester,
      eraKey: 'red',
      pile: halfGone.piles.single,
    );
    expect(
      leaving.rows.top - standing.rows.top,
      inInclusiveRange(
        SnowmanPicture.sinkPixels / 2 - 2,
        SnowmanPicture.sinkPixels / 2 + 2,
      ),
    );
    expect(leaving.rows.bottom, standing.rows.bottom);
    expect(leaving.shows(_nose), isFalse);
    expect(yard.step(SnowYard.leaveSeconds).piles, isEmpty);
  });
}

bool _same(Uint8List a, Uint8List b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
