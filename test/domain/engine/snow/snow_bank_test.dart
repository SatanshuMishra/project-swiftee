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

  test('snow stops at its cap and melts with the season', () {
    final bank = bankOf(SnowShape.flat, cap: 10, width: 200)..fill(1);
    final holds = bank.amount;
    bank.fill(0);
    for (var x = 5.0; x < 200; x += 10) {
      bank.add(x, holds * 10 / 20);
    }
    expect(bank.amount, closeTo(holds * 10, 0.01));

    settleFor(bank, 60);
    for (var x = 0.0; x <= 200; x += 0.5) {
      expect(bank.depthAt(x), lessThanOrEqualTo(12.5), reason: 'x $x');
    }
    final first = bank.amount;
    expect(first, greaterThan(holds * 0.9));

    settleFor(bank, 60, strength: 0.2);
    expect(bank.amount, lessThan(first / 3));
  });

  test('a slow push piles snow ahead of the cursor and loses none', () {
    final bank = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final before = bank.amount;
    final middle = bank.depthAt(160);
    final ahead = bank.depthAt(226);

    final loose = sweep(bank, fromX: 100, toX: 220, y: -4, seconds: 1.2);

    expect(loose, isEmpty);
    expect(bank.amount, closeTo(before, 0.01));
    expect(bank.depthAt(160), lessThan(middle / 2));
    expect(bank.depthAt(226), greaterThan(ahead));

    settleFor(bank, 1);
    expect(bank.depthAt(160), lessThan(middle * 2 / 3));
  });

  test('a fast swipe throws part of the snow into the air', () {
    final fast = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final half = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final before = fast.amount;

    final thrown = sweep(fast, fromX: 100, toX: 220, y: -4, seconds: 0.1);
    final slower = sweep(half, fromX: 100, toX: 220, y: -4, seconds: 0.2);

    expect(thrown, isNotEmpty);
    expect(totalOf(thrown), greaterThan(totalOf(slower)));
    expect(fast.amount + totalOf(thrown), closeTo(before, 0.01));
  });

  test('a cursor above the snow moves nothing', () {
    final bank = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final before = profileOf(bank);

    final loose = sweep(bank, fromX: 100, toX: 220, y: -60, seconds: 0.3);

    expect(loose, isEmpty);
    expect(profileOf(bank), before);
  });

  test('a push past the end of a flat edge throws that snow off', () {
    final bank = bankOf(SnowShape.flat, cap: 15, width: 120)..fill(1);
    final before = bank.amount;

    final loose = sweep(bank, fromX: 90, toX: 119, y: -2, seconds: 0.5);

    expect(loose, isNotEmpty);
    expect(loose.every((snow) => snow.x == 120), isTrue);
    expect(bank.amount + totalOf(loose), closeTo(before, 0.01));
  });

  test('a cursor moving straight down pushes snow to both sides', () {
    final bank = bankOf(SnowShape.ground, cap: 30, width: 600)..fill(0.8);
    final left = bank.depthAt(290);
    final right = bank.depthAt(310);
    final before = bank.amount;

    final loose = bank.brush(
      fromX: 300,
      fromY: -30,
      toX: 300,
      toY: -2,
      seconds: 0.5,
    );

    expect(loose, isEmpty);
    expect(bank.depthAt(290), greaterThan(left));
    expect(bank.depthAt(310), greaterThan(right));
    expect(bank.amount, closeTo(before, 0.01));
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

  test('a share outside nothing to everything is refused', () {
    final bank = bankOf(SnowShape.flat, cap: 15, width: 300);

    expect(() => bank.shed(1.5), throwsArgumentError);
    expect(() => SnowBank(shape: SnowShape.flat, cap: 0), throwsArgumentError);
  });
}
