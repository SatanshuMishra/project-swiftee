import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_bank.dart';

const double frame = 1 / 60;

SnowBank bankOf(
  SnowShape shape, {
  required double cap,
  required double width,
  required double share,
}) {
  return SnowBank(shape: shape, cap: cap, random: math.Random(7))
    ..resize(width)
    ..fill(share);
}

double deepestRestingX(SnowBank resting) {
  var deepest = 0.0;
  var deepestDepth = -1.0;
  for (var x = 0.0; x <= resting.width; x += 1) {
    final depth = resting.depthAt(x);
    if (depth > deepestDepth) {
      deepestDepth = depth;
      deepest = x;
    }
  }
  return deepest;
}

double meanDepth(SnowBank bank, {required double from, required double to}) {
  var sum = 0.0;
  var count = 0;
  for (var x = from; x <= to; x += 1) {
    sum += bank.depthAt(x);
    count++;
  }
  return sum / count;
}

double totalOf(List<LooseSnow> loose) =>
    loose.fold(0, (sum, snow) => sum + snow.amount);

List<LooseSnow> push(
  SnowBank bank, {
  required double fromX,
  required double toX,
  required double y,
  required double speed,
  bool settleBetween = false,
  void Function()? afterEveryCall,
}) {
  final perCall = speed * frame;
  final distance = toX - fromX;
  final calls = (distance / perCall).ceil();
  final loose = <LooseSnow>[];
  for (var i = 0; i < calls; i++) {
    loose.addAll(
      bank.brush(
        fromX: fromX + math.min(i * perCall, distance),
        fromY: y,
        toX: fromX + math.min((i + 1) * perCall, distance),
        toY: y,
        seconds: frame,
      ),
    );
    afterEveryCall?.call();
    if (settleBetween) {
      bank.settle(frame);
      afterEveryCall?.call();
    }
  }
  return loose;
}

void main() {
  test('a landing eases in over about a second', () {
    for (final (shape, width, cap) in [
      (SnowShape.ground, 1024.0, 30.0),
      (SnowShape.flat, 300.0, 9.0),
    ]) {
      final bank = bankOf(shape, cap: cap, width: width, share: 0.3);
      final resting = bankOf(shape, cap: cap, width: width, share: 1);
      final x = deepestRestingX(resting);
      final before = bank.amount;

      bank.add(x, 60);

      expect(bank.amount, closeTo(before, 0.001), reason: '$shape');
      for (var call = 1; call <= 180; call++) {
        final depth = bank.depthAt(x);
        bank.settle(frame);
        expect(
          bank.depthAt(x) - depth,
          lessThanOrEqualTo(0.12),
          reason: '$shape call $call',
        );
        if (call == 60) {
          expect(
            bank.amount - before,
            inInclusiveRange(42, 54),
            reason: '$shape after one second',
          );
        }
      }
      expect(
        bank.amount - before,
        greaterThanOrEqualTo(57),
        reason: '$shape after three seconds',
      );
    }
  });

  test('a swept place stays bare until snow lands on it', () {
    final bank = bankOf(SnowShape.flat, cap: 9, width: 300, share: 0.62);
    double swept() => meanDepth(bank, from: 90, to: 210);
    final before = swept();

    push(bank, fromX: 60, toX: 240, y: -1, speed: 490);
    final afterSweep = swept();

    for (var i = 0; i < 30 * 60; i++) {
      bank.settle(frame);
    }
    final leftAlone = swept();

    for (var landing = 0; landing < 240; landing++) {
      bank.add(95 + 110 * landing / 239, 2);
      for (var i = 0; i < 15; i++) {
        bank.settle(frame);
      }
    }
    final landedOn = swept();

    expect(afterSweep, lessThan(before * 0.25));
    expect(leftAlone, closeTo(afterSweep, 0.15));
    expect(landedOn, greaterThanOrEqualTo(before * 0.6));
  });

  test('a push leaves a low wide pile and no spike', () {
    for (final speed in [490.0, 120.0]) {
      final bank = bankOf(SnowShape.ground, cap: 30, width: 1024, share: 0.62);
      final resting = bankOf(SnowShape.ground, cap: 30, width: 1024, share: 1);
      final before = bank.amount;
      void noSpike() {
        for (var x = 0.0; x <= bank.width; x += 1) {
          expect(
            bank.depthAt(x),
            lessThanOrEqualTo(resting.depthAt(x) * 1.12 + 4.5),
            reason: 'ground at $speed, x $x',
          );
        }
      }

      final loose = push(
        bank,
        fromX: 300,
        toX: 700,
        y: -8,
        speed: speed,
        settleBetween: true,
        afterEveryCall: noSpike,
      );

      for (var x = 320.0; x <= 680; x += 1) {
        expect(
          bank.depthAt(x),
          lessThanOrEqualTo(9.5),
          reason: 'cut ground at $speed, x $x',
        );
      }
      if (speed == 490) {
        expect(
          totalOf(loose),
          lessThanOrEqualTo((before - bank.amount) * 0.36),
        );
      }
    }

    final edge = bankOf(SnowShape.flat, cap: 9, width: 300, share: 0.62);
    final resting = bankOf(SnowShape.flat, cap: 9, width: 300, share: 1);
    final before = meanDepth(edge, from: 90, to: 210);
    void lowPile() {
      for (var x = 240.0; x <= 270; x += 1) {
        expect(
          edge.depthAt(x),
          lessThanOrEqualTo(resting.depthAt(x) * 1.4 + 2),
          reason: 'edge x $x',
        );
      }
    }

    lowPile();
    final loose = push(
      edge,
      fromX: 60,
      toX: 240,
      y: -1,
      speed: 490,
      settleBetween: true,
      afterEveryCall: lowPile,
    );

    expect(meanDepth(edge, from: 90, to: 210), lessThan(before * 0.25));
    for (final snow in loose) {
      expect(snow.y, greaterThanOrEqualTo(9));
    }
  });

  test('a pushed pile stops changing within five seconds', () {
    for (final (shape, width, cap, y, strength) in [
      (SnowShape.ground, 1024.0, 30.0, -8.0, 1.0),
      (SnowShape.ground, 1024.0, 30.0, -2.0, 1.0),
      (SnowShape.ground, 1024.0, 30.0, -1.0, 0.2),
      (SnowShape.flat, 300.0, 9.0, -1.0, 1.0),
      (SnowShape.flat, 300.0, 9.0, -1.0, 0.2),
      (SnowShape.round, 300.0, 9.0, 40.0, 1.0),
      (SnowShape.ears, 300.0, 9.0, 20.0, 1.0),
    ]) {
      for (final speed in [490.0, 120.0]) {
        final bank = bankOf(shape, cap: cap, width: width, share: 0.62);
        final label = '$shape at y $y, strength $strength, speed $speed';
        for (var i = 0; i < 10 * 60; i++) {
          bank.settle(frame, strength: strength);
        }
        final pushedFrom = bank.revision;
        push(
          bank,
          fromX: width * 0.1,
          toX: width * 0.6,
          y: y,
          speed: speed,
          settleBetween: true,
        );
        expect(bank.revision, greaterThan(pushedFrom), reason: label);
        for (var i = 0; i < 5 * 60; i++) {
          bank.settle(frame, strength: strength);
        }
        final quietFrom = bank.revision;
        for (var i = 0; i < 20 * 60; i++) {
          bank.settle(frame, strength: strength);
        }
        expect(bank.revision, quietFrom, reason: label);
      }
    }
  });
}
