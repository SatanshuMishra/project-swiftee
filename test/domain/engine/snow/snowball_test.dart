import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/snow/snowball.dart';

const double frame = 1 / 60;

double degrees(double radians) => radians * 180 / math.pi;

double directionOf(double x, double y) => math.atan2(y, x);

double angleBetween(double first, double second) {
  final difference = (first - second).abs() % (2 * math.pi);
  return math.min(difference, 2 * math.pi - difference);
}

(double, double) flickAt(double speed, double radians) =>
    (speed * math.cos(radians), speed * math.sin(radians));

bool flightHits(Snowball ball, SnowTarget target) {
  var flying = ball;
  for (var elapsed = 0.0; elapsed < 2; elapsed += frame) {
    flying = flying.step(frame);
    if (flying.hits(target)) {
      return true;
    }
  }
  return false;
}

void main() {
  final fullGrip = const SnowballGrip().hold(4);

  test('a held ball starts at once and grows from the sky to its largest', () {
    const fresh = SnowballGrip();
    expect(fresh.radius, closeTo(SnowballGrip.smallest, 1e-9));
    expect(fresh.heldFor, 0);
    expect(fresh.full, isFalse);

    final aSecond = fresh.hold(1);
    expect(aSecond.area, closeTo(fresh.area + 900, 1e-6));
    expect(aSecond.heldFor, closeTo(1, 1e-9));

    final weak = fresh.hold(1, strength: 0.5);
    expect(weak.area, closeTo(fresh.area + 450, 1e-6));

    final rolled = fresh.hold(1, scooped: 300, rolling: true);
    expect(rolled.area, closeTo(fresh.area + 300, 1e-6));
    expect(rolled.heldFor, closeTo(1, 1e-9));

    var grip = fresh;
    final radii = <double>[grip.radius];
    for (var i = 0; i < 300; i++) {
      grip = grip.hold(frame);
      radii.add(grip.radius);
    }
    expect(grip.full, isTrue);
    expect(grip.radius, closeTo(SnowballGrip.largest, 1e-9));
    final fullAt = radii.indexWhere(
      (radius) => radius >= SnowballGrip.largest - 1e-9,
    );
    expect(fullAt * frame, inInclusiveRange(3.5, 4.2));
    for (var i = 1; i <= fullAt; i++) {
      expect(radii[i], greaterThan(radii[i - 1]), reason: 'frame $i');
    }

    expect(
      fresh.hold(0.5, scooped: 100000).radius,
      closeTo(SnowballGrip.largest, 1e-9),
    );
  });

  test('a flick throws the ball the way it was flicked', () {
    final ball = fullGrip.release(
      x: 100,
      y: 600,
      vx: 900,
      vy: -500,
      peak: 1100,
    )!;

    expect(
      degrees(
        angleBetween(directionOf(ball.vx, ball.vy), directionOf(900, -500)),
      ),
      lessThan(2),
    );

    final heights = <double>[ball.y];
    var flying = ball;
    for (var i = 0; i < 120; i++) {
      flying = flying.step(frame);
      heights.add(flying.y);
    }
    final highest = heights.reduce(math.min);
    expect(highest, lessThan(ball.y));
    expect(heights.last, greaterThan(highest));
    expect(heights.indexOf(highest), inExclusiveRange(0, heights.length - 1));
  });

  test('a drop leaves no faster than 90 across and never upwards', () {
    final shoved = fullGrip.release(
      x: 100,
      y: 300,
      vx: 1000,
      vy: 0,
      peak: 200,
    )!;
    expect(shoved.thrown, isFalse);
    expect(shoved.vx, 90);

    final backwards = fullGrip.release(
      x: 100,
      y: 300,
      vx: -1000,
      vy: 0,
      peak: 200,
    )!;
    expect(backwards.vx, -90);

    final lifted = fullGrip.release(
      x: 100,
      y: 300,
      vx: 0,
      vy: -300,
      peak: 300,
    )!;
    expect(lifted.thrown, isFalse);
    expect(lifted.vy, 0);

    final pushedDown = fullGrip.release(
      x: 100,
      y: 300,
      vx: 0,
      vy: 300,
      peak: 300,
    )!;
    expect(pushedDown.vy, closeTo(60, 1e-9));
  });

  test('aim help bends only a near throw', () {
    const startX = 100.0;
    const startY = 300.0;
    const target = SnowTarget(
      id: 'misu',
      left: startX + 400 - 36,
      top: startY - 31,
      width: 72,
      height: 62,
    );
    const sixteenDegrees = 16 * math.pi / 180;

    for (final offLine in [-sixteenDegrees, sixteenDegrees]) {
      final (vx, vy) = flickAt(1000, offLine);
      final unaided = fullGrip.release(
        x: startX,
        y: startY,
        vx: vx,
        vy: vy,
        peak: 1000,
      )!;
      final aided = fullGrip.release(
        x: startX,
        y: startY,
        vx: vx,
        vy: vy,
        peak: 1000,
        targets: const [target],
      )!;

      expect(flightHits(aided, target), isTrue, reason: 'flick $offLine');
      expect(
        math.sqrt(aided.vx * aided.vx + aided.vy * aided.vy),
        closeTo(
          math.sqrt(unaided.vx * unaided.vx + unaided.vy * unaided.vy),
          0.01,
        ),
        reason: 'flick $offLine',
      );
    }

    const wide = -40 * math.pi / 180;
    final (wideX, wideY) = flickAt(1000, wide);
    final wideBall = fullGrip.release(
      x: startX,
      y: startY,
      vx: wideX,
      vy: wideY,
      peak: 1000,
      targets: const [target],
    )!;
    expect(
      degrees(angleBetween(directionOf(wideBall.vx, wideBall.vy), wide)),
      lessThan(1),
    );
  });
}
