import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/snow/flake_field.dart';

const double frame = 1 / 30;

typedef Spot = ({double x, double y});

typedef Motion = ({double dx, double dy, double speed, int count});

FlakeField scatteredField(
  int seed, {
  double width = 1024,
  double height = 800,
}) {
  final field = FlakeField(random: Random(seed))
    ..resize(width, height)
    ..wanted = 150;
  field.scatter();
  return field;
}

List<Spot> spotsOf(FlakeField field) => field.fallingSpots.toList();

Motion motionBetween(
  List<Spot> before,
  List<Spot> after, {
  required double width,
  required double height,
  required double seconds,
}) {
  var dx = 0.0;
  var dy = 0.0;
  var speed = 0.0;
  var count = 0;
  for (var i = 0; i < before.length && i < after.length; i++) {
    final from = before[i];
    final to = after[i];
    final inside =
        from.x >= 0 &&
        from.x <= width &&
        from.y >= 0 &&
        from.y <= height &&
        to.x >= 0 &&
        to.x <= width &&
        to.y >= 0 &&
        to.y <= height;
    final stepX = to.x - from.x;
    final stepY = to.y - from.y;
    if (!inside || stepX.abs() > 60 || stepY.abs() > 60) {
      continue;
    }
    dx += stepX;
    dy += stepY;
    speed += sqrt(stepX * stepX + stepY * stepY) / seconds;
    count++;
  }
  return (
    dx: count == 0 ? 0 : dx / count,
    dy: count == 0 ? 0 : dy / count,
    speed: count == 0 ? 0 : speed / count,
    count: count,
  );
}

double meanX(List<Spot> spots) =>
    spots.fold(0.0, (sum, spot) => sum + spot.x) / spots.length;

double usualSpeed(FlakeField field) {
  var speed = 0.0;
  var samples = 0;
  for (var i = 0; i < 10; i++) {
    final before = spotsOf(field);
    field.step(frame);
    final motion = motionBetween(
      before,
      spotsOf(field),
      width: 1024,
      height: 800,
      seconds: frame,
    );
    speed += motion.speed * motion.count;
    samples += motion.count;
  }
  return speed / samples;
}

void main() {
  test('a shake never stops the snowfall', () {
    final field = scatteredField(7);
    var callsBelow = 0;
    bool land(double x, double fromY, double toY, double amount) {
      if (toY <= 780) {
        return false;
      }
      callsBelow++;
      return callsBelow % 3 == 0;
    }

    for (var i = 0; i < 150; i++) {
      field.step(frame, land: land);
      expect(field.falling, 150);
      expect(field.loose, lessThanOrEqualTo(240));
    }

    field.swirl();
    for (var i = 0; i < 3; i++) {
      field
        ..carry(60, 0)
        ..carry(-60, 0);
    }
    var refused = 0.0;
    for (var i = 0; i < 40; i++) {
      refused += field.toss(
        x: 100 + i * 20,
        y: 500,
        vx: i.isEven ? 120 : -120,
        vy: -200,
        amount: 300,
      );
      expect(field.loose, lessThanOrEqualTo(240));
    }
    expect(refused, greaterThan(0));
    expect(refused + field.looseAmount, closeTo(12000, 0.01));
    expect(field.falling, 150);

    var downwards = 0.0;
    var measured = 0;
    for (var i = 0; i < 360; i++) {
      final before = spotsOf(field);
      field.step(frame, land: land);
      expect(field.falling, 150);
      expect(field.loose, lessThanOrEqualTo(240));
      if (i >= 240) {
        final motion = motionBetween(
          before,
          spotsOf(field),
          width: 1024,
          height: 800,
          seconds: frame,
        );
        downwards += motion.dy * motion.count;
        measured += motion.count;
      }
    }
    expect(measured, greaterThan(0));
    expect(downwards / measured, greaterThan(0));
  });

  test('a resized window keeps the same snowfall evenly spread', () {
    final field = scatteredField(3);
    final shares = [
      for (final spot in spotsOf(field)) (x: spot.x / 1024, y: spot.y / 800),
    ];

    void expectSameShares(double width, double height) {
      field.resize(width, height);
      final spots = spotsOf(field);
      expect(field.falling, 150);
      expect(spots, hasLength(150));
      for (var i = 0; i < spots.length; i++) {
        expect(spots[i].x / width, closeTo(shares[i].x, 0.001));
        expect(spots[i].y / height, closeTo(shares[i].y, 0.001));
      }
      final quarters = List<int>.filled(4, 0);
      for (final spot in spots) {
        final right = spot.x >= width / 2 ? 1 : 0;
        final lower = spot.y >= height / 2 ? 2 : 0;
        quarters[right + lower]++;
      }
      for (final count in quarters) {
        expect(count, greaterThanOrEqualTo(15));
      }
    }

    expectSameShares(1900, 1200);
    expectSameShares(686, 571);
  });

  test('moving the window leaves the snow behind', () {
    final moved = scatteredField(11);
    final still = scatteredField(11);

    final before = spotsOf(moved);
    moved.carry(40, 0);
    final after = spotsOf(moved);
    expect(meanX(after), lessThan(meanX(before) - 10));

    final firstStep = spotsOf(moved);
    moved.step(frame);
    still.step(frame);
    final drift = motionBetween(
      firstStep,
      spotsOf(moved),
      width: 1024,
      height: 800,
      seconds: frame,
    );
    expect(drift.dx, lessThan(-2));

    for (var i = 0; i < 119; i++) {
      moved.step(frame);
      still.step(frame);
    }
    final usual = usualSpeed(still);
    expect(usualSpeed(moved), closeTo(usual, usual / 5));
  });

  test('a lower wanted fades the surplus out where it is', () {
    final field = scatteredField(5);
    final before = spotsOf(field);

    field.wanted = 90;
    expect(field.falling, 90);
    field.step(frame);
    final visible = [
      for (var i = 0; i < field.opacity.length; i++)
        if (field.opacity[i] > 0) i,
    ];
    expect(visible.length, greaterThan(90));
    expect(spotsOf(field).first.y, closeTo(before.first.y, 5));

    for (var i = 0; i < 60; i++) {
      field.step(frame);
      expect(field.falling, 90);
    }
    final stillVisible = [
      for (var i = 0; i < field.opacity.length; i++)
        if (field.opacity[i] > 0) i,
    ];
    expect(stillVisible, hasLength(90));

    field.wanted = 400;
    expect(field.falling, 150);
    expect(
      field.fallingSpots.where((spot) => spot.y < 0).length,
      greaterThanOrEqualTo(60),
    );
  });

  test('a snowball takes the flakes it gathers out of the air', () {
    final field = FlakeField(random: Random(9))..resize(400, 400);
    field
      ..wanted = 0
      ..toss(x: 200, y: 200, vx: 0, vy: 0, amount: 170);
    expect(field.loose, 10);
    expect(field.looseAmount, closeTo(170, 1e-9));

    var gathered = 0.0;
    for (var i = 0; i < 60 && field.loose > 0; i++) {
      gathered += field.gather(
        x: 200,
        y: 200,
        reach: 120,
        radius: 12,
        seconds: frame,
      );
      field.step(frame);
    }
    expect(field.loose, 0);
    expect(gathered, closeTo(170, 1e-9));
    expect(field.looseAmount, 0);
  });

  test('a passing cursor pushes the flakes near it', () {
    final pushed = scatteredField(13);
    final untouched = scatteredField(13);
    pushed.stir(x: 512, y: 400, vx: 900, vy: 0, seconds: 0.2);

    var nearGain = 0.0;
    var farGain = 0.0;
    for (var i = 0; i < pushed.vx.length; i++) {
      final dx = pushed.x[i] - 512;
      final dy = pushed.y[i] - 400;
      final gain = pushed.vx[i] - untouched.vx[i];
      final distanceSquared = dx * dx + dy * dy;
      if (distanceSquared < 100 * 100) {
        nearGain = max(nearGain, gain);
      } else if (distanceSquared > 120 * 120) {
        farGain = max(farGain, gain.abs());
      }
    }
    expect(nearGain, greaterThan(50));
    expect(nearGain, lessThanOrEqualTo(900 * 5.5 * 0.05 + 1e-3));
    expect(farGain, 0);
  });
}
