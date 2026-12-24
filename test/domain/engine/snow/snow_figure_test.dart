import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_figure.dart';

const double frame = 1 / 60;

SnowFigure stepFor(SnowFigure figure, double seconds) {
  var stepped = figure;
  final frames = (seconds / frame).round();
  for (var i = 0; i < frames; i++) {
    stepped = stepped.step(frame);
  }
  return stepped;
}

void main() {
  test('three hits collapse a snow figure and it builds itself again', () {
    var figure = const SnowFigure();
    expect(figure.built, 1);
    expect(figure.fallen, isFalse);
    expect(figure.moving, isFalse);

    figure = figure.struck(600);
    var widestLean = 0.0;
    var highestHop = 0.0;
    for (var i = 0; i < 30; i++) {
      figure = figure.step(frame);
      expect(figure.angle.abs(), lessThanOrEqualTo(16));
      if (figure.angle > widestLean) {
        widestLean = figure.angle;
      }
      if (figure.hop > highestHop) {
        highestHop = figure.hop;
      }
    }
    expect(widestLean, greaterThanOrEqualTo(8));
    expect(highestHop, greaterThan(0));
    figure = stepFor(figure, 0.5);

    figure = stepFor(figure.struck(-600), 1);
    expect(figure.built, 1);
    expect(figure.fallen, isFalse);

    figure = figure.struck(600);
    expect(figure.fallen, isTrue);
    expect(figure.built, lessThan(0.1));

    figure = stepFor(figure, 4);
    expect(figure.built, inInclusiveRange(0.2, 0.9));
    expect(figure.fallen, isFalse);

    figure = stepFor(figure, 8);
    expect(figure.built, 1);
    expect(figure.fallen, isFalse);
    expect(figure.moving, isFalse);
    expect(figure.angle, 0);
    expect(figure.hop, 0);

    figure = stepFor(figure.struck(600), 1);
    figure = stepFor(figure.struck(600), 1);
    expect(figure.fallen, isFalse);
    expect(figure.built, 1);
    figure = figure.struck(600);
    expect(figure.fallen, isTrue);
  });

  test('a struck figure leans away from the ball', () {
    final fromTheRight = stepFor(const SnowFigure().struck(-400), 0.1);
    final fromTheLeft = stepFor(const SnowFigure().struck(400), 0.1);
    expect(fromTheRight.angle, lessThan(-8));
    expect(fromTheLeft.angle, greaterThan(8));
  });

  test('a nudge sways a figure without counting as a hit', () {
    var figure = const SnowFigure().struck(600).struck(600);
    for (var i = 0; i < 5; i++) {
      figure = figure.nudged(40);
    }
    expect(figure.fallen, isFalse);
    expect(stepFor(figure, 0.1).angle, greaterThan(0));
    expect(figure.struck(600).fallen, isTrue);
  });

  test('a fallen figure that is struck stays fallen', () {
    final fallen = const SnowFigure().struck(600).struck(600).struck(600);
    final half = stepFor(fallen, 1);
    expect(half.struck(600).fallen, isTrue);
    expect(half.struck(600).built, half.built);
  });

  test('a late frame moves a figure as a run of short frames does', () {
    final struck = const SnowFigure().struck(600);
    final late = struck.step(2);
    final smooth = stepFor(struck, 2);
    expect(late.angle, closeTo(smooth.angle, 0.01));
    expect(late.hop, closeTo(smooth.hop, 0.01));
    expect(late.built, smooth.built);
    expect(late.angle.abs(), lessThanOrEqualTo(16));
  });
}
