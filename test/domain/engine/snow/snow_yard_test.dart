import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_yard.dart';

const double ground = 1024;

SnowYard landAll(SnowYard yard, double radius, List<double> places) {
  var landed = yard;
  for (final x in places) {
    landed = landed.landed(x: x, radius: radius, width: ground);
  }
  return landed;
}

void main() {
  test('a landed ball becomes a snowball, a layer or a hit', () {
    final one = const SnowYard().landed(x: 400, radius: 34, width: ground);
    expect(one.piles, hasLength(1));
    expect(one.piles.single.x, 400);
    expect(one.piles.single.balls, [34]);

    final two = one.landed(x: 405, radius: 22, width: ground);
    expect(two.piles, hasLength(1));
    expect(two.piles.single.id, one.piles.single.id);
    expect(two.piles.single.x, 400);
    expect(two.piles.single.balls, [34, 22]);

    final three = two.landed(x: 398, radius: 30, width: ground);
    expect(three.piles, hasLength(1));
    final snowman = three.piles.single;
    expect(snowman.id, one.piles.single.id);
    expect(snowman.balls, hasLength(3));
    expect(snowman.balls[0], closeTo(34, 0.01));
    expect(snowman.balls[1], closeTo(27.2, 0.01));
    expect(snowman.balls[2], closeTo(21.76, 0.01));

    expect(three.meeting(400, 20), SnowMeeting.hit(snowman.id));
    expect(three.piles.single, snowman);

    final once = three.struck(snowman.id, 300);
    expect(once.piles.single.standing, isTrue);
    expect(once.piles.single.hits, 1);
    final twice = once.struck(snowman.id, 300);
    expect(twice.piles.single.standing, isTrue);
    expect(twice.piles.single.hits, 2);
    expect(twice.struck(snowman.id, 300).step(1.3).piles, isEmpty);

    final small = landAll(const SnowYard(), 15, [600]);
    final grown = small.landed(x: 600, radius: 19, width: ground);
    expect(grown.piles, hasLength(1));
    expect(grown.piles.single.balls, [19, 15]);

    final crowded = landAll(const SnowYard(), 10, [
      100,
      250,
      400,
      550,
      700,
      850,
    ]);
    expect(crowded.piles.first.x, 100);
    expect(crowded.piles.first.standing, isFalse);
    expect(
      crowded.piles.skip(1).map((pile) => pile.standing),
      everyElement(isTrue),
    );
    expect(crowded.step(1.3).piles.map((pile) => pile.x), [
      250,
      400,
      550,
      700,
      850,
    ]);

    final beside = landAll(const SnowYard(), 20, [300, 330]);
    expect(beside.piles, hasLength(2));
    expect(beside.piles.map((pile) => pile.balls.length), [1, 1]);
    expect(beside.piles[0].x, closeTo(300, 1e-9));
    expect(beside.piles[1].x, closeTo(343, 1e-9));

    final loose = landAll(const SnowYard(), 12, [500]);
    expect(loose.struck(loose.piles.single.id, -200).step(1.3).piles, isEmpty);
  });
}
