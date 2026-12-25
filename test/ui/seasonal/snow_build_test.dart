import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/season.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_yard.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/season_controller.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_host.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figures.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_ledge.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';
import 'package:swiftie_quiz/ui/seasonal/snowman_picture.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

const _screen = Key('screen');
const _winter = Season(event: SeasonalEvent.winter, strength: 1);
const _frame = Duration(milliseconds: 33);
const Size _window = Size(1024, 800);

final class _Weather extends SeasonController {
  @override
  Season? build() => _winter;
}

ProviderContainer _container() {
  final container = ProviderContainer.test(
    overrides: [
      seasonProvider.overrideWith(_Weather.new),
      clockProvider.overrideWithValue(() => DateTime(2026, 12, 24, 12)),
      randomProvider.overrideWithValue(Random(7)),
    ],
  );
  container.read(gameControllerProvider.notifier).setSeasonalEffects(true);
  return container;
}

Widget _app(
  ProviderContainer container, {
  SnowFigureSize figures = SnowFigureSize.none,
  SnowFigureSize builds = SnowFigureSize.large,
  Widget content = const SizedBox.expand(),
}) => UncontrolledProviderScope(
  container: container,
  child: MaterialApp(
    theme: AppTheme.dark,
    themeAnimationDuration: Duration.zero,
    home: Material(
      color: const Color(0xFF4A4A4A),
      animationDuration: Duration.zero,
      child: SeasonalHost(
        screen: KeyedSubtree(key: _screen, child: content),
        figures: figures,
        builds: builds,
      ),
    ),
  ),
);

void _sizeWindow(WidgetTester tester) {
  tester.view.physicalSize = _window;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

SnowScene _sceneOf(WidgetTester tester) =>
    SeasonalScope.of(tester.element(find.byKey(_screen)))!;

final class _Hand {
  _Hand(this.tester, this.mouse);

  final WidgetTester tester;
  final TestGesture mouse;
  Duration stamp = const Duration(seconds: 1);

  Future<void> wait(Duration length) async {
    final end = length.inMicroseconds;
    for (var spent = 0; spent < end; spent += _frame.inMicroseconds) {
      await tester.pump(_frame);
      stamp += _frame;
    }
  }

  Future<void> moveTo(Offset at) async {
    await mouse.moveTo(at, timeStamp: stamp);
  }

  Future<void> press(Offset at) async {
    await mouse.moveTo(at, timeStamp: stamp);
    await mouse.down(at, timeStamp: stamp);
  }

  Future<void> release() async {
    await mouse.up(timeStamp: stamp);
    await tester.pump();
  }
}

Future<_Hand> _hand(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: const Offset(5, 5));
  addTearDown(mouse.removePointer);
  return _Hand(tester, mouse);
}

bool _holds(Element ancestor, Element target) {
  if (identical(ancestor, target)) {
    return true;
  }
  var found = false;
  target.visitAncestorElements((element) {
    found = identical(element, ancestor);
    return !found;
  });
  return found;
}

int _childIndexHolding(Element stack, Element target) {
  var index = -1;
  var at = 0;
  stack.visitChildren((child) {
    if (_holds(child, target)) {
      index = at;
    }
    at++;
  });
  return index;
}

Element _sharedStack(Element first, Element second) {
  Element? shared;
  second.visitAncestorElements((element) {
    if (element.widget is Stack && _holds(element, first)) {
      shared = element;
      return false;
    }
    return true;
  });
  return shared!;
}

SnowPile _pileAt(SnowScene scene, double x) =>
    scene.yard.piles.firstWhere((pile) => (pile.x - x).abs() <= 1);

void _expectStacked(SnowPile pile) {
  for (var i = 1; i < pile.balls.length; i++) {
    final share = pile.balls[i] / pile.balls[i - 1];
    expect(share, inInclusiveRange(0.545, 0.805), reason: 'ball $i');
  }
}

void main() {
  testWidgets(
    'no snowman stands by itself and built things show where they should',
    (tester) async {
      _sizeWindow(tester);
      final container = _container();
      addTearDown(container.dispose);
      final hand = await _hand(tester);
      await tester.pumpWidget(_app(container, figures: SnowFigureSize.large));
      final scene = _sceneOf(tester);
      await hand.wait(const Duration(seconds: 12));
      expect(scene.figures.map((standing) => standing.kind), [
        SnowFigureKind.snowMisu,
      ]);
      expect(scene.yard.piles, isEmpty);

      await hand.press(const Offset(300, 400));
      await hand.wait(const Duration(milliseconds: 1500));
      await hand.release();
      await hand.wait(const Duration(seconds: 2));
      final pile = scene.yard.piles.single;
      expect(pile.balls, hasLength(1));
      expect(pile.x, closeTo(300, 1));
      final picture = find.byType(SnowmanPicture);
      final large = tester.getRect(picture);
      expect(large.bottom, closeTo(_window.height, 8));
      final pictureElement = picture.evaluate().single;
      final screenElement = find.byKey(_screen).evaluate().single;
      final stack = _sharedStack(pictureElement, screenElement);
      expect(
        _childIndexHolding(stack, pictureElement),
        lessThan(_childIndexHolding(stack, screenElement)),
      );

      await tester.pumpWidget(
        _app(
          container,
          figures: SnowFigureSize.large,
          builds: SnowFigureSize.small,
        ),
      );
      expect(tester.getRect(picture).width, closeTo(large.width / 2, 1));

      await tester.pumpWidget(
        _app(
          container,
          figures: SnowFigureSize.large,
          builds: SnowFigureSize.none,
        ),
      );
      expect(picture, findsNothing);
      expect(scene.yard.piles, hasLength(1));

      await tester.pumpWidget(_app(container, figures: SnowFigureSize.large));
      expect(tester.getRect(picture).width, closeTo(large.width, 1));

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(container, figures: SnowFigureSize.large));
      final fresh = _sceneOf(tester);
      expect(identical(fresh, scene), isFalse);
      await hand.wait(const Duration(seconds: 12));
      expect(fresh.yard.piles, isEmpty);
      expect(fresh.figures.map((standing) => standing.kind), [
        SnowFigureKind.snowMisu,
      ]);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('the mouse builds a snowman of three balls', (tester) async {
    _sizeWindow(tester);
    final container = _container();
    addTearDown(container.dispose);
    final hand = await _hand(tester);
    await tester.pumpWidget(_app(container));
    final scene = _sceneOf(tester);
    await hand.wait(const Duration(seconds: 1));

    await hand.press(const Offset(300, 400));
    await tester.pump();
    expect(scene.grip, isNotNull);
    expect(scene.grip!.radius, closeTo(8, 0.01));
    await hand.wait(const Duration(seconds: 1));
    await hand.release();
    await hand.wait(const Duration(seconds: 2));
    final first = scene.yard.piles.single;
    expect(first.x, closeTo(300, 1));
    expect(first.balls.single, inInclusiveRange(17.5, 20));

    await hand.press(const Offset(300, 300));
    await hand.wait(const Duration(milliseconds: 600));
    await hand.release();
    await hand.wait(const Duration(seconds: 2));
    final two = scene.yard.piles.single;
    expect(two.id, first.id);
    expect(two.balls, hasLength(2));
    expect(two.balls.first, greaterThan(two.balls.last));
    _expectStacked(two);

    expect(scene.flakes.loose, 0);
    await hand.press(const Offset(700, 300));
    await hand.wait(const Duration(milliseconds: 100));
    await hand.release();
    expect(scene.flakes.loose, 0);
    await hand.wait(const Duration(seconds: 2));
    expect(scene.yard.piles.map((pile) => (pile.id, pile.x, pile.balls)), [
      (two.id, two.x, two.balls),
    ]);
    expect(scene.balls, isEmpty);

    await hand.press(const Offset(600, 400));
    await hand.wait(const Duration(seconds: 1));
    await hand.release();
    await hand.wait(const Duration(seconds: 2));
    expect(scene.yard.piles, hasLength(2));
    final loose = _pileAt(scene, 600);
    expect(loose.balls, hasLength(1));

    final centre = Offset(
      loose.x,
      scene.restLineAt(loose.x) - loose.balls.single,
    );
    await hand.press(centre);
    await tester.pump();
    expect(scene.grip!.radius, closeTo(loose.balls.single, 0.5));
    expect(scene.yard.piles.where((pile) => pile.id == loose.id), isEmpty);
    const carried = Offset(300, 200);
    const moves = 30;
    for (var i = 1; i <= moves; i++) {
      await hand.moveTo(Offset.lerp(centre, carried, i / moves)!);
      await hand.wait(_frame);
    }
    await hand.wait(const Duration(milliseconds: 400));
    await hand.release();
    await hand.wait(const Duration(seconds: 2));
    final snowman = scene.yard.piles.single;
    expect(snowman.x, closeTo(300, 1));
    expect(snowman.balls, hasLength(3));
    _expectStacked(snowman);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a quick click on settled snow leaves it as it was', (
    tester,
  ) async {
    _sizeWindow(tester);
    const onGround = Offset(100, 795);

    Future<({double ground, double shelf})> clicked(
      SnowShape shape, {
      required bool press,
    }) async {
      final container = _container();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: const Offset(5, 5));
      final hand = _Hand(tester, mouse);
      await tester.pumpWidget(
        _app(
          container,
          content: Center(
            child: SnowLedge(
              shape: shape,
              cap: 9,
              child: const SizedBox(width: 300, height: 40),
            ),
          ),
        ),
      );
      final scene = _sceneOf(tester);
      await hand.wait(const Duration(seconds: 3));
      final shelf = scene.ledges.single;
      final middle = shelf.bank.width / 2;
      final onShelf = Offset(shelf.box.center.dx, shelf.box.top - 3);

      Future<void> clickFromAbove(Offset at) async {
        for (var i = 0; i <= 10; i++) {
          await hand.moveTo(Offset(at.dx, at.dy - 60 + 6 * i));
          await hand.wait(_frame);
        }
        await hand.wait(const Duration(seconds: 1));
        if (press) {
          await hand.press(at);
        } else {
          await hand.moveTo(at);
        }
        await hand.wait(const Duration(milliseconds: 100));
        if (press) {
          await hand.release();
        } else {
          await tester.pump();
        }
        expect(scene.grip, isNull, reason: '$shape at $at');
      }

      await clickFromAbove(onShelf);
      final shelfDepth = shelf.bank.depthAt(middle);
      await hand.moveTo(Offset(onShelf.dx, 200));
      await hand.moveTo(Offset(onGround.dx, 200));
      await clickFromAbove(onGround);
      final groundDepth = scene.ground.depthAt(onGround.dx);
      await hand.wait(const Duration(seconds: 1));
      expect(scene.playerBalls, isEmpty, reason: '$shape');
      expect(scene.yard.piles, isEmpty, reason: '$shape');
      await tester.pumpWidget(const SizedBox());
      await mouse.removePointer();
      container.dispose();
      return (ground: groundDepth, shelf: shelfDepth);
    }

    for (final shape in const [
      SnowShape.flat,
      SnowShape.round,
      SnowShape.ears,
    ]) {
      final untouched = await clicked(shape, press: false);
      final tapped = await clicked(shape, press: true);
      expect(untouched.ground, greaterThan(4), reason: '$shape');
      expect(untouched.shelf, greaterThan(0.5), reason: '$shape');
      expect(
        tapped.ground,
        closeTo(untouched.ground, 0.25),
        reason: 'ground beside a $shape shelf',
      );
      expect(
        tapped.shelf,
        closeTo(untouched.shelf, 0.1),
        reason: 'a $shape shelf',
      );
    }
  });

  testWidgets('built things hidden in Play together are left as they were', (
    tester,
  ) async {
    _sizeWindow(tester);
    final container = _container();
    addTearDown(container.dispose);
    final hand = await _hand(tester);
    await tester.pumpWidget(_app(container));
    final scene = _sceneOf(tester);
    await hand.wait(const Duration(seconds: 1));
    for (final hold in const [1500, 1000]) {
      await hand.press(const Offset(500, 600));
      await hand.wait(Duration(milliseconds: hold));
      await hand.release();
      await hand.wait(const Duration(seconds: 2));
    }
    await hand.press(const Offset(200, 600));
    await hand.wait(const Duration(milliseconds: 1500));
    await hand.release();
    await hand.wait(const Duration(seconds: 2));
    List<(int, double, List<double>, int)> built() => [
      for (final pile in scene.yard.piles)
        (pile.id, pile.x, pile.balls, pile.hits),
    ];
    final menu = built();
    expect(menu.map((pile) => pile.$3.length), [2, 1]);

    await tester.pumpWidget(_app(container, builds: SnowFigureSize.none));
    final ground = scene.ground.amount;
    for (final x in const <double>[500, 200, 150, 350, 650, 850]) {
      await hand.press(Offset(x, 400));
      await hand.wait(const Duration(milliseconds: 1000));
      await hand.release();
      await hand.wait(const Duration(seconds: 2));
      expect(built(), menu, reason: 'a drop at $x');
    }
    expect(find.byType(SnowmanPicture), findsNothing);
    expect(scene.ground.amount, greaterThan(ground));

    await tester.pumpWidget(_app(container));
    await hand.wait(const Duration(seconds: 1));
    expect(built(), menu);
    expect(find.byType(SnowmanPicture), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a half-size snowball is picked up where it is drawn', (
    tester,
  ) async {
    _sizeWindow(tester);
    final container = _container();
    addTearDown(container.dispose);
    final hand = await _hand(tester);
    await tester.pumpWidget(_app(container));
    final scene = _sceneOf(tester);
    await hand.wait(const Duration(seconds: 1));
    await hand.press(const Offset(300, 400));
    await hand.wait(const Duration(milliseconds: 1500));
    await hand.release();
    await hand.wait(const Duration(seconds: 2));
    final ball = scene.yard.piles.single;

    await tester.pumpWidget(_app(container, builds: SnowFigureSize.small));
    final drawn = tester.getRect(find.byType(SnowmanPicture));
    expect(drawn.height, closeTo(ball.bottom, 0.5));

    await hand.press(Offset(ball.x, drawn.top - 3));
    await tester.pump();
    expect(scene.grip!.radius, closeTo(8, 0.01));
    expect(scene.yard.piles.single.id, ball.id);
    await hand.release();

    await hand.wait(const Duration(milliseconds: 300));
    await hand.press(drawn.center);
    await tester.pump();
    expect(scene.grip!.radius, closeTo(ball.bottom, 0.5));
    expect(scene.yard.piles, isEmpty);
    await hand.release();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a built thing stays on the ground when the ground moves', (
    tester,
  ) async {
    _sizeWindow(tester);
    final container = _container();
    addTearDown(container.dispose);
    final hand = await _hand(tester);
    await tester.pumpWidget(_app(container));
    final scene = _sceneOf(tester);
    await hand.wait(const Duration(seconds: 1));
    await hand.press(const Offset(500, 600));
    await hand.wait(const Duration(milliseconds: 1500));
    await hand.release();
    await hand.wait(const Duration(seconds: 2));
    final ball = scene.yard.piles.single;
    final before = scene.restLineAt(ball.x);
    expect(tester.getRect(find.byType(SnowmanPicture)).bottom, before);

    await hand.moveTo(Offset(ball.x - 90, 798));
    for (var i = 1; i <= 30; i++) {
      await hand.moveTo(Offset(ball.x - 90 + 180 * i / 30, 798));
      await hand.wait(_frame);
    }
    await hand.moveTo(const Offset(500, 300));
    await hand.wait(const Duration(seconds: 2));

    final after = scene.restLineAt(ball.x);
    expect(after, isNot(closeTo(before, 0.5)));
    expect(tester.getRect(find.byType(SnowmanPicture)).bottom, after);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('falling snow ignores the pointer', (tester) async {
    _sizeWindow(tester);
    const frames = 91;
    const from = Offset(100, 100);
    const to = Offset(900, 500);

    Future<List<List<({double x, double y})>>> snowfall({
      required bool moving,
    }) async {
      final container = _container();
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      if (moving) {
        await mouse.addPointer(location: from);
      }
      await tester.pumpWidget(_app(container));
      final scene = _sceneOf(tester);
      final seen = <List<({double x, double y})>>[];
      var stamp = const Duration(seconds: 1);
      for (var i = 0; i < frames; i++) {
        if (moving) {
          const half = frames ~/ 2;
          final share = i <= half ? i / half : (frames - 1 - i) / half;
          await mouse.moveTo(Offset.lerp(from, to, share)!, timeStamp: stamp);
        }
        await tester.pump(_frame);
        stamp += _frame;
        seen.add(scene.flakes.fallingSpots.toList());
      }
      if (moving) {
        await mouse.removePointer();
      }
      await tester.pumpWidget(const SizedBox());
      container.dispose();
      return seen;
    }

    final pushed = await snowfall(moving: true);
    final alone = await snowfall(moving: false);
    expect(pushed, hasLength(frames));
    expect(pushed.first, isNotEmpty);
    for (var frame = 0; frame < frames; frame++) {
      expect(pushed[frame].length, alone[frame].length, reason: 'frame $frame');
      for (var i = 0; i < pushed[frame].length; i++) {
        final a = pushed[frame][i];
        final b = alone[frame][i];
        expect(
          (a.x - b.x).abs() < 0.001 && (a.y - b.y).abs() < 0.001,
          isTrue,
          reason: 'flake $i moved apart in frame $frame',
        );
      }
    }
  });
}
