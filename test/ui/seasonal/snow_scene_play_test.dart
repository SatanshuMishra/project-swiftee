import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';

const double _step = 1 / 60;
const Size _window = Size(1024, 800);

SnowScene _scene({required double wanted, required bool gently}) =>
    SnowScene(random: Random(7))
      ..resize(_window)
      ..wanted = wanted
      ..begin(gently: gently);

int _stepsOf(double seconds) => (seconds / _step).round();

double _meanDepth(SnowScene scene, double from, double to) {
  var sum = 0.0;
  var count = 0;
  for (var x = from; x <= to; x += 1) {
    sum += scene.ground.depthAt(x);
    count++;
  }
  return sum / count;
}

void main() {
  test('a held ball is there at once and grows faster when rolled', () {
    final still = _scene(wanted: 150, gently: false);
    addTearDown(still.dispose);
    const held = Offset(500, 300);
    still.startGrip(held);
    expect(still.grip!.radius, closeTo(8, 1e-9));
    final radii = <double, double>{};
    var stepped = 0;
    for (final seconds in const [1.0, 2.0, 4.0, 6.0]) {
      while (stepped < _stepsOf(seconds)) {
        still
          ..holdGrip(held, _step)
          ..step(_step);
        stepped++;
      }
      radii[seconds] = still.grip!.radius;
    }
    expect(radii[1], inInclusiveRange(17.5, 20));
    expect(radii[2], inInclusiveRange(24, 26.5));
    expect(radii[4], closeTo(34, 1e-6));
    expect(radii[6], closeTo(34, 1e-6));

    final rolled = _scene(wanted: 150, gently: false);
    addTearDown(rolled.dispose);
    final before = _meanDepth(rolled, 220, 480);
    expect(before, greaterThan(0));
    rolled.startGrip(const Offset(200, 790));
    final steps = _stepsOf(1);
    for (var i = 1; i <= steps; i++) {
      rolled
        ..holdGrip(Offset(200 + 300 * i / steps, 790), _step)
        ..step(_step);
    }
    expect(rolled.grip!.radius, greaterThanOrEqualTo(22));
    expect(_meanDepth(rolled, 220, 480), lessThan(before * 0.6));
  });

  test('settled snow is redrawn when it changes and only then', () {
    final scene = _scene(wanted: 0, gently: false);
    addTearDown(scene.dispose);
    var told = 0;
    scene.groundChanges.addListener(() => told++);
    var settling = 0;
    while (scene.flakes.falling > 0 || scene.flakes.loose > 0) {
      scene.step(_step);
      settling++;
      expect(settling, lessThan(_stepsOf(60)), reason: 'snow never cleared');
    }
    for (var i = 0; i < _stepsOf(5); i++) {
      scene.step(_step);
    }

    told = 0;
    for (var i = 0; i < 300; i++) {
      scene.step(_step);
    }
    expect(told, 0);

    scene.ground.add(500, 60);
    var toldSteps = 0;
    var depth = scene.ground.depthAt(500);
    var steepest = 0.0;
    for (var i = 0; i < 60; i++) {
      told = 0;
      scene.step(_step);
      if (told > 0) {
        toldSteps++;
      }
      final next = scene.ground.depthAt(500);
      steepest = max(steepest, next - depth);
      depth = next;
    }
    expect(toldSteps, greaterThanOrEqualTo(55));
    expect(steepest, lessThanOrEqualTo(0.12));
    expect(steepest, greaterThan(0));

    for (var i = 0; i < _stepsOf(5); i++) {
      scene.step(_step);
    }
    told = 0;
    for (var i = 0; i < 300; i++) {
      scene.step(_step);
    }
    expect(told, 0, reason: 'the landing never finished');

    const sweepSteps = 49;
    for (var i = 0; i < sweepSteps; i++) {
      scene
        ..brush(
          from: Offset(100 + 400 * i / sweepSteps, 796),
          to: Offset(100 + 400 * (i + 1) / sweepSteps, 796),
          seconds: _step,
        )
        ..step(_step);
    }
    var thrownLanding = 0;
    while (scene.flakes.loose > 0) {
      scene.step(_step);
      thrownLanding++;
      expect(
        thrownLanding,
        lessThan(_stepsOf(30)),
        reason: 'thrown snow never landed',
      );
    }
    for (var i = 0; i < _stepsOf(5); i++) {
      scene.step(_step);
    }
    told = 0;
    for (var i = 0; i < 300; i++) {
      scene.step(_step);
    }
    expect(told, 0, reason: 'the swept ground never stopped changing');
  });

  test('a quick press leaves the snow as it was', () {
    for (final (place, letGo) in [
      (const Offset(500, 400), true),
      (const Offset(500, 400), false),
      (const Offset(800, 120), true),
      (const Offset(500, 795), true),
      (const Offset(500, 790), false),
      (const Offset(200, 785), true),
    ]) {
      final scene = _scene(wanted: 0, gently: false);
      addTearDown(scene.dispose);
      for (var i = 0; i < _stepsOf(6); i++) {
        scene.step(_step);
      }
      final ground = scene.ground.amount;
      final label = 'at $place, ${letGo ? 'let go' : 'dropped'}';

      scene.startGrip(place);
      for (var i = 0; i < 6; i++) {
        scene
          ..holdGrip(place, _step)
          ..step(_step);
      }
      if (letGo) {
        expect(
          scene.releaseGrip(at: place, velocity: Offset.zero, peak: 0),
          isNull,
          reason: label,
        );
      } else {
        scene.dropGrip();
      }
      for (var i = 0; i < _stepsOf(2); i++) {
        scene.step(_step);
        expect(scene.flakes.loose, 0, reason: label);
      }
      expect(scene.grip, isNull, reason: label);
      expect(scene.playerBalls, isEmpty, reason: label);
      expect(scene.yard.piles, isEmpty, reason: label);
      expect(scene.ground.amount, ground, reason: label);
    }
  });

  test('snow turned on while the app is open comes in gently', () {
    final atOnce = _scene(wanted: 150, gently: false);
    addTearDown(atOnce.dispose);
    atOnce.step(_step);
    expect(atOnce.flakes.falling, 150);
    final full = atOnce.ground.amount;
    expect(full, greaterThan(0));

    final gentle = _scene(wanted: 150, gently: true);
    addTearDown(gentle.dispose);
    final readings = <double, ({int falling, double amount, double lower})>{};
    var stepped = 0;
    for (final seconds in const [0.5, 1.0, 1.5, 3.5, 7.2, 13.5]) {
      while (stepped < _stepsOf(seconds)) {
        gentle.step(_step);
        stepped++;
      }
      final spots = gentle.flakes.fallingSpots.toList();
      readings[seconds] = (
        falling: gentle.flakes.falling,
        amount: gentle.ground.amount,
        lower: spots.isEmpty
            ? 0
            : spots.where((spot) => spot.y > 400).length / spots.length,
      );
    }
    expect(gentle.arriving, isFalse);
    expect(readings[0.5]!.falling, lessThanOrEqualTo(30));
    expect(readings[0.5]!.amount, lessThan(full * 0.01));
    expect(readings[1.0]!.amount, lessThan(full * 0.02));
    expect(readings[1.5]!.falling, inInclusiveRange(60, 90));
    expect(readings[1.5]!.lower, greaterThanOrEqualTo(0.3));
    expect(readings[3.5]!.falling, greaterThanOrEqualTo(143));
    expect(readings[7.2]!.amount, inInclusiveRange(full * 0.4, full * 0.62));
    expect(readings[13.5]!.amount, inInclusiveRange(full * 0.95, full * 1.12));
  });
}
