import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/snow/snowball.dart';

void main() {
  test('a flick throws, a still hand drops and a quick tap makes nothing', () {
    final grip = const SnowballGrip().hold(1);

    final flicked = grip.release(x: 500, y: 300, vx: 600, vy: -200, peak: 700)!;
    expect(flicked.thrown, isTrue);
    expect(flicked.vx, closeTo(450, 1e-9));
    expect(flicked.vy, closeTo(-150, 1e-9));

    final still = grip.release(x: 500, y: 300, vx: 0, vy: 0, peak: 0)!;
    expect(still.thrown, isFalse);
    expect(still.vx, 0);
    expect(still.vy, 0);
    expect(still.radius, closeTo(grip.radius, 1e-9));

    final diedFlick = grip.release(x: 500, y: 300, vx: 100, vy: 0, peak: 400)!;
    expect(diedFlick.thrown, isFalse);
    expect(diedFlick.vx, closeTo(20, 1e-9));
    expect(diedFlick.vy, 0);

    final slowCarry = grip.release(x: 500, y: 300, vx: 200, vy: 0, peak: 250)!;
    expect(slowCarry.thrown, isFalse);
    expect(slowCarry.vx, closeTo(40, 1e-9));
    expect(slowCarry.vy, 0);

    expect(
      const SnowballGrip()
          .hold(0.1)
          .release(x: 500, y: 300, vx: 0, vy: 0, peak: 0),
      isNull,
    );

    final pickedUp = const SnowballGrip.pickedUp(20)
        .hold(0.05)
        .release(x: 500, y: 300, vx: 0, vy: 0, peak: 0)!;
    expect(pickedUp.thrown, isFalse);
    expect(pickedUp.radius, closeTo(20, 0.5));

    final wild = grip.release(x: 500, y: 300, vx: 4000, vy: -4000, peak: 6000)!;
    expect(wild.thrown, isTrue);
    expect(wild.vx, inInclusiveRange(0, 1100));
    expect(wild.vx, greaterThan(0));
    expect(-wild.vy, inInclusiveRange(0, 1000));
    expect(wild.vy, lessThan(0));

    final flown = flicked.step(0.1);
    expect(flown.x - flicked.x, closeTo(45, 1e-9));
    expect(flicked.y - flown.y, inInclusiveRange(10, 10.5));

    final fallen = still.step(0.1);
    expect(fallen.y - still.y, inInclusiveRange(7, 8));
    expect(fallen.x, still.x);
    expect(fallen.vx, 0);
  });
}
