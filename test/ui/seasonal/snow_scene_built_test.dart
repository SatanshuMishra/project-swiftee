import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_yard.dart';
import 'package:swiftie_quiz/domain/engine/snow/snowball.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';

const double _step = 1 / 60;
const Size _window = Size(1024, 800);

int _stepsOf(double seconds) => (seconds / _step).round();

SnowScene _quietScene({double builtScale = 1}) {
  final scene = SnowScene(random: Random(7))
    ..resize(_window)
    ..wanted = 0
    ..begin(gently: false)
    ..builtScale = builtScale;
  addTearDown(scene.dispose);
  for (var i = 0; i < _stepsOf(1); i++) {
    scene.step(_step);
  }
  return scene;
}

void _hold(SnowScene scene, Offset at, double seconds) {
  scene.startGrip(at);
  for (var i = 0; i < _stepsOf(seconds); i++) {
    scene
      ..holdGrip(at, _step)
      ..step(_step);
  }
}

Snowball _flyOut(SnowScene scene) {
  Snowball? last;
  for (var i = 0; i < _stepsOf(5) && scene.playerBalls.isNotEmpty; i++) {
    last = scene.playerBalls.single;
    scene.step(_step);
  }
  expect(scene.playerBalls, isEmpty, reason: 'the ball never came down');
  return last!;
}

Snowball _drop(SnowScene scene, Offset at, double seconds) {
  _hold(scene, at, seconds);
  expect(
    scene.releaseGrip(at: at, velocity: Offset.zero, peak: 0)?.thrown,
    isFalse,
  );
  return _flyOut(scene);
}

void _throw(SnowScene scene, Offset from, Offset velocity) {
  _hold(scene, from, 0.3);
  expect(
    scene.releaseGrip(at: from, velocity: velocity, peak: 1500)?.thrown,
    isTrue,
  );
  _flyOut(scene);
}

void _settle(SnowScene scene, double seconds) {
  for (var i = 0; i < _stepsOf(seconds); i++) {
    scene.step(_step);
  }
}

SnowPile _snowmanAt(SnowScene scene, double x) {
  _drop(scene, Offset(x, 500), 2);
  _drop(scene, Offset(x, 500), 1.2);
  final snowman = scene.yard.piles.single;
  expect(snowman.balls, hasLength(2));
  return snowman;
}

void main() {
  test('a dropped ball lands on a built thing at the size it is drawn', () {
    for (final scale in const [1.0, 0.5]) {
      final scene = _quietScene(builtScale: scale);
      final snowman = _snowmanAt(scene, 500);
      final drawnTop =
          scene.restLineAt(snowman.x) - snowman.height * scene.builtScale;

      final last = _drop(scene, const Offset(500, 500), 0.8);
      final ended = last.step(_step);

      expect(last.y + last.radius, lessThan(drawnTop), reason: 'at $scale');
      expect(
        ended.y + ended.radius,
        greaterThanOrEqualTo(drawnTop),
        reason: 'at $scale',
      );
      expect(scene.yard.piles.single.balls, hasLength(3), reason: 'at $scale');

      final full = scene.yard.piles.single;
      final fullTop = scene.restLineAt(full.x) - full.height * scale;
      final struck = _drop(scene, const Offset(500, 500), 0.8).step(_step);
      expect(
        struck.y + struck.radius,
        greaterThanOrEqualTo(fullTop),
        reason: 'hit at $scale',
      );
      expect(scene.yard.piles.single.hits, 1, reason: 'hit at $scale');
      expect(scene.yard.piles.single.balls, hasLength(3), reason: 'at $scale');
    }
  });

  test('a loose snowball is picked up where it is drawn', () {
    for (final scale in const [1.0, 0.5]) {
      final scene = _quietScene(builtScale: scale);
      _drop(scene, const Offset(300, 500), 2);
      final ball = scene.yard.piles.single;
      final radius = ball.bottom * scale;
      final rest = scene.restLineAt(ball.x);

      expect(
        scene.looseSnowballAt(Offset(ball.x, rest - radius)),
        isTrue,
        reason: 'centre at $scale',
      );
      expect(
        scene.looseSnowballAt(Offset(ball.x, rest - 2 * radius - 4)),
        isFalse,
        reason: 'above at $scale',
      );
    }

    final hidden = _quietScene();
    _drop(hidden, const Offset(300, 500), 2);
    final ball = hidden.yard.piles.single;
    final rest = hidden.restLineAt(ball.x);
    hidden.builtScale = 0;
    expect(hidden.looseSnowballAt(Offset(ball.x, rest - ball.bottom)), isFalse);
    final last = _drop(hidden, const Offset(300, 500), 1);
    expect(last.step(_step).y + last.radius, greaterThanOrEqualTo(rest));
  });

  test('a thrown ball strikes a built thing where it is drawn', () {
    for (final scale in const [1.0, 0.5]) {
      final scene = _quietScene(builtScale: scale);
      final snowman = _snowmanAt(scene, 500);
      final rest = scene.restLineAt(500);
      final drawnTop = rest - snowman.height * scale;

      _throw(
        scene,
        Offset(420, drawnTop - 12.3 - 8 - 2.7),
        const Offset(1400, 0),
      );
      expect(scene.yard.piles.single.hits, 0, reason: 'over it at $scale');

      _throw(scene, Offset(420, drawnTop + 6), const Offset(1400, 0));
      expect(scene.yard.piles.single.hits, 1, reason: 'into it at $scale');
    }
  });

  test('one thrown ball bursts a loose snowball', () {
    for (final scale in const [1.0, 0.5]) {
      final scene = _quietScene(builtScale: scale);
      _drop(scene, const Offset(500, 500), 2);
      final ball = scene.yard.piles.single;
      _throw(scene, const Offset(500, 560), const Offset(0, 1000));
      expect(scene.yard.piles.single.hits, 1, reason: 'from above at $scale');
      expect(scene.yard.piles.single.standing, isFalse);
      _settle(scene, SnowYard.leaveSeconds + 0.1);
      expect(scene.yard.piles, isEmpty, reason: 'from above at $scale');

      _drop(scene, const Offset(500, 500), 2);
      final drawnTop = scene.restLineAt(500) - 2 * ball.bottom * scale;
      _throw(scene, Offset(420, drawnTop - 6 - 2.7), const Offset(1400, 0));
      expect(scene.yard.piles.single.hits, 1, reason: 'across at $scale');
    }
  });

  test(
    'a ball dropped while built things are hidden leaves them as they were',
    () {
      final scene = _quietScene();
      _snowmanAt(scene, 500);
      _drop(scene, const Offset(200, 500), 2);
      List<(int, double, List<double>, int, bool)> built() => [
        for (final pile in scene.yard.piles)
          (pile.id, pile.x, pile.balls, pile.hits, pile.standing),
      ];
      final before = built();
      expect(before.map((pile) => pile.$3.length), [2, 1]);

      scene.builtScale = 0;
      for (final x in const <double>[500, 200, 150, 350, 650, 850]) {
        final ground = scene.ground.amount;
        final rest = scene.restLineAt(x);
        final last = _drop(scene, Offset(x, 500), 1);
        expect(
          last.step(_step).y + last.radius,
          greaterThanOrEqualTo(rest),
          reason: 'a drop at $x',
        );
        expect(built(), before, reason: 'a drop at $x');
        expect(scene.flakes.loose, greaterThan(0), reason: 'a drop at $x');
        _settle(scene, 3);
        expect(
          scene.ground.amount,
          greaterThan(ground),
          reason: 'a drop at $x',
        );
      }

      scene.builtScale = 1;
      expect(built(), before);
      _drop(scene, const Offset(500, 500), 0.8);
      expect(scene.yard.piles.first.balls, hasLength(3));
    },
  );

  test('a built thing is told when the ground under it moves', () {
    final scene = _quietScene();
    _drop(scene, const Offset(500, 500), 2);
    _settle(scene, 2);
    var told = 0;
    scene.yardChanged.addListener(() => told++);
    _settle(scene, 1);
    expect(told, 0);

    final before = scene.restLineAt(500);
    const sweepSteps = 20;
    for (var i = 0; i < sweepSteps; i++) {
      scene
        ..brush(
          from: Offset(420 + 160 * i / sweepSteps, 798),
          to: Offset(420 + 160 * (i + 1) / sweepSteps, 798),
          seconds: _step,
        )
        ..step(_step);
    }
    expect(scene.restLineAt(500), isNot(before));
    expect(told, greaterThan(0), reason: 'swept under it');

    while (scene.flakes.loose > 0) {
      scene.step(_step);
    }
    _settle(scene, 5);
    told = 0;
    _settle(scene, 5);
    expect(told, 0, reason: 'quiet ground');

    final swept = scene.restLineAt(500);
    scene.ground.add(500, 300);
    _settle(scene, 2);
    expect(scene.restLineAt(500), isNot(swept));
    expect(told, greaterThan(0), reason: 'landed under it');
  });
}
