import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/ui/game/record_player.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_ledge.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

const _window = Key('window');
const _discCap = 9.0;

Widget _player({
  required SnowScene? scene,
  required bool answered,
  bool spinning = false,
}) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.dark,
    themeAnimationDuration: Duration.zero,
    home: RepaintBoundary(
      key: _window,
      child: Material(
        child: SeasonalScope(
          scene: scene,
          child: Center(
            child: RecordPlayer(
              revealed: answered,
              answered: answered,
              spinning: spinning,
            ),
          ),
        ),
      ),
    ),
  ),
);

void _sizeWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<({Uint8List pixels, int width})> _picture(WidgetTester tester) async {
  final element = tester.element(find.byKey(_window));
  final result = await tester.runAsync(() async {
    final image = await captureImage(element);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final width = image.width;
    image.dispose();
    return (pixels: data!.buffer.asUint8List(), width: width);
  });
  return result!;
}

List<Offset> _differing(
  ({Uint8List pixels, int width}) a,
  ({Uint8List pixels, int width}) b,
) {
  expect(a.pixels.length, b.pixels.length);
  final spots = <Offset>[];
  for (var i = 0; i < a.pixels.length; i += 4) {
    if (a.pixels[i] != b.pixels[i] ||
        a.pixels[i + 1] != b.pixels[i + 1] ||
        a.pixels[i + 2] != b.pixels[i + 2]) {
      final index = i ~/ 4;
      spots.add(Offset(index % a.width + 0.5, index ~/ a.width + 0.5));
    }
  }
  return spots;
}

Finder get _ledges => find.descendant(
  of: find.byType(RecordPlayer),
  matching: find.byType(SnowLedge),
);

Finder get _sleeveLedge => find.descendant(
  of: find.byType(RecordSleeve),
  matching: find.byType(SnowLedge),
);

SnowLedgeEdge _edgeOf(SnowScene scene, Finder ledge, WidgetTester tester) {
  final rect = tester.getRect(ledge);
  return scene.ledges.singleWhere(
    (edge) => (edge.box.center - rect.center).distance < 0.5,
  );
}

void _expectSnowOnItsEdges(WidgetTester tester, List<Offset> snow) {
  final sleeveBox = tester.getRect(find.byType(RecordSleeve));
  final sleeveRender = tester.renderObject<RenderBox>(_sleeveLedge);
  final size = sleeveRender.size;
  final corners = [
    sleeveRender.localToGlobal(Offset.zero),
    sleeveRender.localToGlobal(Offset(size.width, 0)),
    sleeveRender.localToGlobal(Offset(0, size.height)),
    sleeveRender.localToGlobal(Offset(size.width, size.height)),
  ];
  final drawnLeft = corners.map((c) => c.dx).reduce(min);
  final drawnRight = corners.map((c) => c.dx).reduce(max);
  final drawnBottom = corners.map((c) => c.dy).reduce(max);
  final topA = corners[0];
  final topB = corners[1];
  double topAt(double x) {
    final span = topB.dx - topA.dx;
    if (span.abs() < 1e-6) {
      return min(topA.dy, topB.dy);
    }
    final t = (x - topA.dx) / span;
    return topA.dy + (topB.dy - topA.dy) * t;
  }

  final disc = tester.getRect(_ledges.first);
  final centre = disc.center;
  final radius = disc.width / 2;
  var rightOfSleeve = 0;
  for (final spot in snow) {
    final overSleeve = spot.dx >= drawnLeft - 2 && spot.dx <= drawnRight + 2;
    if (overSleeve && spot.dy <= topAt(spot.dx) + 3) {
      continue;
    }
    if (spot.dx > sleeveBox.right) {
      if (spot.dx > sleeveBox.right + 2) {
        rightOfSleeve++;
      }
      final distance = (spot - centre).distance;
      expect(
        distance - radius,
        lessThanOrEqualTo(_discCap * 1.25 + 1),
        reason: 'snow at $spot floats off the record',
      );
      expect(
        radius - distance,
        lessThanOrEqualTo(3),
        reason: 'snow at $spot lies inside the record',
      );
      continue;
    }
    final wholeInside =
        spot.dx - 0.5 >= drawnLeft &&
        spot.dx + 0.5 <= drawnRight &&
        spot.dy < drawnBottom;
    expect(
      wholeInside,
      isFalse,
      reason: 'snow at $spot shows through the cover',
    );
    if (spot.dx < drawnLeft - 2 || spot.dx > drawnRight + 2) {
      fail('snow at $spot lies beside the sleeve');
    }
  }
  expect(rightOfSleeve, greaterThanOrEqualTo(50));
}

void main() {
  testWidgets(
    'snow on the record never shows through the cover and never leaves its edge',
    (tester) async {
      for (final size in const [
        Size(1024, 800),
        Size(686, 571),
        Size(1900, 1200),
      ]) {
        _sizeWindow(tester, size);
        final scene = SnowScene(random: Random(11))
          ..resize(size)
          ..begin(gently: false);
        addTearDown(scene.dispose);
        var answered = false;

        Future<void> compareNow() async {
          await tester.pumpWidget(_player(scene: scene, answered: answered));
          final snowy = await _picture(tester);
          await tester.pumpWidget(_player(scene: null, answered: answered));
          final plain = await _picture(tester);
          _expectSnowOnItsEdges(tester, _differing(snowy, plain));
          await tester.pumpWidget(_player(scene: scene, answered: answered));
        }

        await tester.pumpWidget(_player(scene: scene, answered: answered));
        await tester.pumpAndSettle();
        await compareNow();
        answered = true;
        await tester.pumpWidget(_player(scene: scene, answered: answered));
        for (final wait in const [80, 120, 140, 300]) {
          await tester.pump(Duration(milliseconds: wait));
          await compareNow();
        }
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets('a spinning record throws its snow off and gathers none', (
    tester,
  ) async {
    const size = Size(1024, 800);
    _sizeWindow(tester, size);
    final scene = SnowScene(random: Random(5))
      ..resize(size)
      ..begin(gently: false);
    addTearDown(scene.dispose);
    await tester.pumpWidget(_player(scene: scene, answered: false));
    await tester.pump();
    final disc = _edgeOf(scene, _ledges.first, tester);
    final sleeve = _edgeOf(scene, _sleeveLedge, tester);
    expect(disc.bank.amount, greaterThan(0));
    expect(sleeve.bank.amount, greaterThan(0));
    final discBox = disc.box;

    void tossOntoDisc() {
      for (final share in const [0.72, 0.8, 0.88]) {
        scene.toss(
          at: Offset(discBox.left + discBox.width * share, discBox.top - 12),
          velocity: const Offset(0, 60),
          amount: 34,
        );
      }
    }

    await tester.pumpWidget(
      _player(scene: scene, answered: false, spinning: true),
    );
    await tester.pump();
    expect(disc.bank.amount, 0);
    expect(scene.flakes.loose, greaterThan(0));
    for (var frame = 0; frame < 150; frame++) {
      if (frame % 30 == 0) {
        tossOntoDisc();
      }
      scene.step(1 / 30);
      await tester.pump(const Duration(milliseconds: 33));
      expect(disc.bank.amount, 0);
      expect(sleeve.bank.amount, greaterThan(0));
    }

    await tester.pumpWidget(_player(scene: scene, answered: false));
    await tester.pump();
    expect(disc.bank.amount, 0);
    for (var frame = 0; frame < 90; frame++) {
      if (frame % 30 == 0) {
        tossOntoDisc();
      }
      scene.step(1 / 30);
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(disc.bank.amount, greaterThan(0));
    expect(sleeve.bank.amount, greaterThan(0));
    await tester.pumpWidget(const SizedBox());
  });
}
