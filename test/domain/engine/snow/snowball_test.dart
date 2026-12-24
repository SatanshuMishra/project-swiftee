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
  final fullGrip = const SnowballGrip().hold(0.55);

  test('a press gathers a full ball in half a second', () {
    var grip = const SnowballGrip().hold(0.1);
    expect(grip.gathering, isFalse);
    expect(grip.full, isFalse);

    final radii = <double>[grip.radius];
    final fulls = <bool>[grip.full];
    for (var i = 0; i < 27; i++) {
      grip = grip.hold(frame);
      radii.add(grip.radius);
      fulls.add(grip.full);
    }

    expect(grip.gathering, isTrue);
    expect(grip.full, isTrue);
    expect(grip.radius, closeTo(13, 0.5));
    expect(fulls.sublist(0, fulls.length - 1), everyElement(isFalse));
    final growing = radii.sublist(4);
    for (var i = 1; i < growing.length; i++) {
      expect(growing[i], greaterThan(growing[i - 1]), reason: 'step $i');
    }

    final plain = const SnowballGrip().hold(0.3);
    final scooping = const SnowballGrip().hold(0.3, scooped: 8);
    expect(scooping.radius, greaterThan(plain.radius));
  });

  test('a flick throws the ball the way it was flicked', () {
    final ball = fullGrip.release(x: 100, y: 600, vx: 900, vy: -500)!;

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

  test('a ball let go without a flick crumbles', () {
    expect(fullGrip.release(x: 100, y: 300, vx: 60, vy: 0), isNull);
    expect(
      const SnowballGrip().hold(0.1).release(x: 100, y: 300, vx: 900, vy: 0),
      isNull,
    );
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
    const eightDegrees = 8 * math.pi / 180;

    for (final offLine in [-eightDegrees, eightDegrees]) {
      final (vx, vy) = flickAt(1000, offLine);
      final unaided = fullGrip.release(x: startX, y: startY, vx: vx, vy: vy)!;
      final aided = fullGrip.release(
        x: startX,
        y: startY,
        vx: vx,
        vy: vy,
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
      targets: const [target],
    )!;
    expect(
      degrees(angleBetween(directionOf(wideBall.vx, wideBall.vy), wide)),
      lessThan(1),
    );
  });
}
