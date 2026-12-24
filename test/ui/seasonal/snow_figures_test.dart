import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/models/era.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figures.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

const _frame = Key('frame');
const double _margin = 30;
const double _height = 145;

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

Future<_Drawn> _draw(
  WidgetTester tester, {
  required SnowFigureKind kind,
  required String eraKey,
  SnowFigure figure = const SnowFigure(),
  double strength = 1,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = const Size(400, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: theme ?? AppTheme.dark,
      themeAnimationDuration: Duration.zero,
      home: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: _frame,
          child: Padding(
            padding: const EdgeInsets.all(_margin),
            child: SnowFigurePicture(
              kind: kind,
              eraKey: eraKey,
              figure: figure,
              height: _height,
              strength: strength,
            ),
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

void main() {
  testWidgets('every era dresses both snow figures', (tester) async {
    for (final theme in [AppTheme.dark, AppTheme.light]) {
      final snowmen = <Uint8List>[];
      for (final era in curatedEras) {
        for (final kind in SnowFigureKind.values) {
          final whole = await _draw(
            tester,
            kind: kind,
            eraKey: era.key,
            theme: theme,
          );
          expect(tester.takeException(), isNull);
          final box = SnowFigurePicture.sizeOf(kind, _height);
          final rows = whole.rows;
          expect(rows.top, greaterThanOrEqualTo(0));
          expect(
            (rows.bottom + 1 - (_margin + box.height)).abs(),
            lessThanOrEqualTo(2),
            reason: '${era.key} $kind floats above its ground',
          );
          if (kind == SnowFigureKind.snowman) {
            snowmen.add(whole.pixels);
          }
          final melted = await _draw(
            tester,
            kind: kind,
            eraKey: era.key,
            strength: 0.27,
            theme: theme,
          );
          final meltedRows = melted.rows;
          final share =
              (meltedRows.bottom - meltedRows.top) / (rows.bottom - rows.top);
          expect(share, inInclusiveRange(0.6, 0.75), reason: era.key);
          expect((meltedRows.bottom - rows.bottom).abs(), lessThanOrEqualTo(1));
          final clothes =
              kind == SnowFigureKind.snowman || era.key != 'folklore'
              ? _clothes[era.key]!
              : 0xFFEFE6D6;
          final head = kind == SnowFigureKind.snowman ? _nose : _catEye;
          for (final drawn in [whole, melted]) {
            expect(drawn.shows(clothes), isTrue, reason: '${era.key} $kind');
            expect(drawn.shows(head), isTrue, reason: '${era.key} $kind');
          }
        }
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

  testWidgets('a fallen figure is a low heap', (tester) async {
    for (final kind in SnowFigureKind.values) {
      final box = SnowFigurePicture.sizeOf(kind, _height);
      final fallen = const SnowFigure().struck(300).struck(300).struck(300);
      expect(fallen.fallen, isTrue);
      var rebuilding = fallen;
      while (rebuilding.built < 0.35) {
        rebuilding = rebuilding.step(1 / 30);
      }
      final ground = _margin + box.height;
      double reach(_Drawn drawn) => ground - drawn.rows.top;
      final heap = await _draw(
        tester,
        kind: kind,
        eraKey: 'red',
        figure: fallen,
      );
      final half = await _draw(
        tester,
        kind: kind,
        eraKey: 'red',
        figure: rebuilding,
      );
      final whole = await _draw(tester, kind: kind, eraKey: 'red');
      expect(reach(heap), lessThan(box.height / 3), reason: '$kind');
      expect(reach(half), greaterThan(box.height / 3), reason: '$kind');
      expect(reach(half), lessThan(reach(whole)), reason: '$kind');
    }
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
