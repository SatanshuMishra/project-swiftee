import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_bank.dart';

const double frame = 1 / 60;

SnowBank bankOf(
  SnowShape shape, {
  required double cap,
  required double width,
  double visibleFrom = 0,
}) {
  return SnowBank(shape: shape, cap: cap, random: math.Random(7))
    ..resize(width, visibleFrom: visibleFrom);
}

void settleFor(SnowBank bank, double seconds, {double strength = 1}) {
  final frames = (seconds / frame).round();
  for (var i = 0; i < frames; i++) {
    bank.settle(frame, strength: strength);
  }
}

List<LooseSnow> sweep(
  SnowBank bank, {
  required double fromX,
  required double toX,
  required double y,
  required double seconds,
}) {
  final calls = (seconds / frame).round();
  final loose = <LooseSnow>[];
  for (var i = 0; i < calls; i++) {
    loose.addAll(
      bank.brush(
        fromX: fromX + (toX - fromX) * i / calls,
        fromY: y,
        toX: fromX + (toX - fromX) * (i + 1) / calls,
        toY: y,
        seconds: frame,
      ),
    );
  }
  return loose;
}

double totalOf(List<LooseSnow> loose) =>
    loose.fold(0, (sum, snow) => sum + snow.amount);

List<double> profileOf(SnowBank bank) => [
  for (var x = 0.0; x <= bank.width; x += 1) bank.depthAt(x),
];

void main() {
  test('snow keeps its shape when its edge changes size', () {
    final bank = bankOf(SnowShape.flat, cap: 15, width: 300)..fill(0.62);
    final shares = [for (var i = 1; i <= 9; i++) i / 10];
    final depths = [for (final share in shares) bank.depthAt(share * 300)];
    final amount = bank.amount;

    for (final width in [160.0, 420.0]) {
      bank.resize(width);
      for (var i = 0; i < shares.length; i++) {
        expect(
          bank.depthAt(shares[i] * width),
          closeTo(depths[i], 1),
          reason: 'share ${shares[i]} at width $width',
        );
      }
      expect(bank.width, width);
      expect(bank.amount / amount, closeTo(width / 300, width / 300 / 10));
    }
  });

  test('no snow lies where the edge is covered', () {
    final bank = bankOf(SnowShape.round, cap: 9, width: 254, visibleFrom: 152)
      ..fill(1)
      ..add(40, 60)
      ..add(100, 60)
      ..add(200, 60);
    settleFor(bank, 5);

    for (var x = 0.0; x < 152; x += 0.5) {
      expect(bank.depthAt(x), 0, reason: 'x $x');
    }
    expect(bank.depthAt(200), greaterThan(0));
    const r = 127.0;
    for (final x in [20.0, 127.0, 200.0, 240.0]) {
      final circle = r - math.sqrt(r * r - (x - r) * (x - r));
      expect(bank.edgeAt(x), closeTo(circle, 0.5), reason: 'x $x');
    }
  });

  test(
    'landed snow fills only its resting shape and melts with the season',
    () {
      final bank = bankOf(SnowShape.flat, cap: 10, width: 200)..fill(1);
      final resting = bankOf(SnowShape.flat, cap: 10, width: 200)..fill(1);
      final holds = bank.amount;
      bank.fill(0);
      for (var x = 5.0; x < 200; x += 10) {
        bank.add(x, holds * 10 / 20);
      }
      expect(bank.amount, 0);

      settleFor(bank, 60);
      for (var x = 0.0; x <= 200; x += 0.5) {
        expect(
          bank.depthAt(x),
          lessThanOrEqualTo(resting.depthAt(x) + 1.6),
          reason: 'x $x',
        );
      }
      final first = bank.amount;
      expect(first, closeTo(holds, holds * 0.02));

      settleFor(bank, 60, strength: 0.2);
      expect(bank.amount, lessThan(first / 3));
    },
  );
  test('a slow push cuts the ground to the cursor and piles snow ahead', () {
    final bank = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final resting = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(1);
    final before = bank.amount;
    final ahead = bank.depthAt(250);

    final loose = sweep(bank, fromX: 100, toX: 220, y: -4, seconds: 1.2);

    expect(bank.depthAt(160), closeTo(4, 0.5));
    expect(bank.depthAt(250), greaterThan(ahead));
    for (var x = 0.0; x <= 600; x += 1) {
      expect(
        bank.depthAt(x),
        lessThanOrEqualTo(resting.depthAt(x) * 1.12 + 4.01),
        reason: 'x $x',
      );
    }
    expect(
      totalOf(loose),
      lessThanOrEqualTo((before - bank.amount) * 0.35 + 0.01),
    );

    settleFor(bank, 1);
    expect(bank.depthAt(160), closeTo(4, 0.5));
  });

  test('a fast swipe throws part of the snow into the air', () {
    final fast = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final half = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final before = fast.amount;

    final thrown = sweep(fast, fromX: 100, toX: 220, y: -4, seconds: 0.1);
    final slower = sweep(half, fromX: 100, toX: 220, y: -4, seconds: 0.2);

    expect(thrown, isNotEmpty);
    expect(totalOf(thrown), greaterThan(totalOf(slower)));
    expect(
      totalOf(thrown),
      lessThanOrEqualTo((before - fast.amount) * 0.35 + 0.01),
    );
  });

  test('a cursor above the snow moves nothing', () {
    final bank = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final before = profileOf(bank);

    final loose = sweep(bank, fromX: 100, toX: 220, y: -60, seconds: 0.3);

    expect(loose, isEmpty);
    expect(profileOf(bank), before);
  });

  test('a push past the end of a flat edge drops that snow below it', () {
    final bank = bankOf(SnowShape.flat, cap: 15, width: 120)..fill(1);
    final before = bank.amount;

    final loose = sweep(bank, fromX: 90, toX: 119, y: -2, seconds: 0.5);

    expect(loose, isNotEmpty);
    expect(loose.every((snow) => snow.y == 9), isTrue);
    expect(loose.every((snow) => snow.x >= 90 && snow.x <= 120), isTrue);
    expect(
      bank.amount + totalOf(loose),
      allOf(lessThanOrEqualTo(before + 0.01), greaterThan(before * 0.9)),
    );
  });

  test('a cursor moving straight down pushes snow to both sides', () {
    final bank = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final resting = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(1);
    final left = bank.depthAt(270);
    final right = bank.depthAt(330);

    bank.brush(fromX: 300, fromY: -30, toX: 300, toY: -2, seconds: 0.5);

    expect(bank.depthAt(270), greaterThan(left));
    expect(bank.depthAt(330), greaterThan(right));
    for (var x = 0.0; x <= 600; x += 1) {
      expect(
        bank.depthAt(x),
        lessThanOrEqualTo(resting.depthAt(x) * 1.12 + 4.01),
        reason: 'x $x',
      );
    }
  });

  test('a moved window slides snow off a flat edge and loses none', () {
    final bank = bankOf(SnowShape.flat, cap: 15, width: 300)..fill(1);
    final before = bank.amount;

    final loose = bank.slosh(30);

    expect(loose, isNotEmpty);
    expect(loose.every((snow) => snow.x == 0), isTrue);
    expect(bank.amount + totalOf(loose), closeTo(before, 0.01));
  });

  test('a moved window keeps the ground snow on the ground', () {
    final bank = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final before = bank.amount;
    final edge = bank.depthAt(599);

    final loose = bank.slosh(-30);

    expect(loose, isEmpty);
    expect(bank.amount, closeTo(before, 0.01));
    expect(bank.depthAt(599), greaterThan(edge));
  });

  test('a shake throws that share of the snow into the air', () {
    final bank = bankOf(SnowShape.ears, cap: 12, width: 90)..fill(1);
    final before = bank.amount;

    final loose = bank.shed(0.4);

    expect(totalOf(loose), closeTo(before * 0.4, 0.01));
    expect(bank.amount, closeTo(before * 0.6, 0.01));
  });

  test('the change count rises only in a call that changes a depth', () {
    final bank = SnowBank(
      shape: SnowShape.flat,
      cap: 9,
      random: math.Random(7),
    );
    expect(bank.revision, 0);

    bank
      ..resize(300)
      ..fill(0.3);
    final filled = bank.revision;
    expect(filled, greaterThan(0));

    bank.add(150, 30);
    expect(bank.revision, filled);

    bank.settle(frame);
    expect(bank.revision, greaterThan(filled));
  });

  test('a bank nothing lands on stops changing within five seconds', () {
    final bank = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.3);
    for (var x = 20.0; x < 600; x += 40) {
      bank.add(x, 40);
    }
    settleFor(bank, 5);
    final revision = bank.revision;
    final profile = profileOf(bank);

    settleFor(bank, 2);

    expect(bank.revision, revision);
    expect(profileOf(bank), profile);
  });

  test('a rolled ball takes the snow it sinks into', () {
    final bank = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final depth = bank.depthAt(300);
    final beside = bank.depthAt(330);
    final before = bank.amount;
    final revision = bank.revision;

    expect(bank.roll(x: 300, y: -depth - 40, radius: 20, seconds: frame), 0);
    expect(bank.revision, revision);

    var taken = 0.0;
    for (var i = 0; i < 60; i++) {
      taken += bank.roll(x: 300, y: -depth - 14, radius: 20, seconds: frame);
    }

    expect(taken, closeTo(before - bank.amount, 0.01));
    expect(bank.depthAt(300), closeTo(depth - 6, 0.3));
    expect(bank.depthAt(330), beside);
  });

  test('raise lifts low snow to a share of its resting shape', () {
    final bank = bankOf(SnowShape.flat, cap: 9, width: 300)..fill(0.6);
    final resting = bankOf(SnowShape.flat, cap: 9, width: 300)..fill(1);
    sweep(bank, fromX: 120, toX: 180, y: -1, seconds: 0.2);
    final centres = [for (var j = 0; j < 100; j++) (j + 0.5) * 3];
    final before = [for (final x in centres) bank.depthAt(x)];

    bank.raise(0.4);

    for (var i = 0; i < centres.length; i++) {
      final floor = resting.depthAt(centres[i]) * 0.4;
      expect(
        bank.depthAt(centres[i]),
        closeTo(math.max(before[i], floor), 0.001),
        reason: 'x ${centres[i]}',
      );
    }
  });

  test(
    'snow heaped on the end of an edge falls off and the ground keeps it',
    () {
      final edge = bankOf(SnowShape.flat, cap: 15, width: 120)..fill(2);
      final edgeResting = bankOf(SnowShape.flat, cap: 15, width: 120)..fill(1);
      final ground = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(2);
      final groundResting = bankOf(SnowShape.ground, cap: 30, width: 600)
        ..fill(1);

      edge.settle(frame);
      ground.settle(frame);

      expect(edge.depthAt(0), closeTo(edgeResting.depthAt(0) + 1.6, 0.001));
      expect(edge.depthAt(120), closeTo(edgeResting.depthAt(120) + 1.6, 0.001));
      expect(ground.depthAt(0), greaterThan(groundResting.depthAt(0) * 1.9));
    },
  );

  test('a share outside nothing to everything is refused', () {
    final bank = bankOf(SnowShape.flat, cap: 15, width: 300);

    expect(() => bank.shed(1.5), throwsArgumentError);
    expect(() => SnowBank(shape: SnowShape.flat, cap: 0), throwsArgumentError);
  });
}
