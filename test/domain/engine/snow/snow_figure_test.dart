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
  test('a figure rises in under a second and then dresses piece by piece', () {
    const rising = SnowFigure();
    expect(rising.stood, 0);
    expect(rising.risen, 0);
    expect(rising.complete, isFalse);
    expect(rising.moving, isTrue);

    final halfway = rising.step(0.475);
    expect(halfway.risen, closeTo(0.5, 1e-9));
    for (var piece = 0; piece < SnowFigure.pieces; piece++) {
      expect(halfway.pieceShown(piece), 0, reason: 'piece $piece');
    }

    final stoodUp = rising.step(1.0);
    expect(stoodUp.risen, 1);
    expect(stoodUp.pieceShown(0), 0);

    final dressing = rising.step(1.2);
    expect(dressing.pieceShown(0), closeTo(0.13 / 0.26, 1e-9));
    expect(dressing.pieceShown(1), closeTo(0.04 / 0.26, 1e-9));
    expect(dressing.pieceShown(2), 0);
    expect(dressing.pieceShown(3), 0);
    expect(dressing.complete, isFalse);

    final scarfOn = rising.step(1.56);
    expect(scarfOn.pieceShown(0), 1);
    expect(scarfOn.pieceShown(2), 1);
    expect(scarfOn.pieceShown(3), closeTo(0.22 / 0.44, 1e-9));
    expect(scarfOn.complete, isFalse);

    final dressed = rising.step(1.8);
    expect(dressed.complete, isTrue);
    expect(dressed.moving, isFalse);
    for (var piece = 0; piece < SnowFigure.pieces; piece++) {
      expect(dressed.pieceShown(piece), 1, reason: 'piece $piece');
    }

    const standing = SnowFigure.standing();
    expect(standing.complete, isTrue);
    expect(standing.risen, 1);
    expect(standing.moving, isFalse);
    expect(() => standing.pieceShown(4), throwsRangeError);
  });

  test('three hits knock a snow figure down and it rises again', () {
    var figure = const SnowFigure.standing();
    expect(figure.fallen, isFalse);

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
    expect(figure.hits, 2);
    expect(figure.fallen, isFalse);
    expect(figure.complete, isTrue);

    figure = figure.struck(600);
    expect(figure.fallen, isTrue);
    expect(figure.complete, isFalse);

    figure = stepFor(figure, 6.9);
    expect(figure.fallen, isTrue);
    expect(figure.moving, isTrue);

    figure = stepFor(figure, 0.2);
    expect(figure.fallen, isFalse);
    expect(figure.hits, 0);
    expect(figure.stood, lessThan(0.2));
    expect(figure.risen, lessThan(0.25));

    figure = stepFor(figure, 3);
    expect(figure.complete, isTrue);
    expect(figure.moving, isFalse);
    expect(figure.angle, 0);
    expect(figure.hop, 0);

    figure = stepFor(figure.struck(600), 1);
    figure = stepFor(figure.struck(600), 1);
    expect(figure.fallen, isFalse);
    figure = figure.struck(600);
    expect(figure.fallen, isTrue);
  });

  test('a struck figure leans away from the ball', () {
    final fromTheRight = stepFor(const SnowFigure.standing().struck(-400), 0.1);
    final fromTheLeft = stepFor(const SnowFigure.standing().struck(400), 0.1);
    expect(fromTheRight.angle, lessThan(-8));
    expect(fromTheLeft.angle, greaterThan(8));
  });

  test('a nudge sways a figure without counting as a hit', () {
    var figure = const SnowFigure.standing().struck(600).struck(600);
    for (var i = 0; i < 5; i++) {
      figure = figure.nudged(40);
    }
    expect(figure.fallen, isFalse);
    expect(stepFor(figure, 0.1).angle, greaterThan(0));
    expect(figure.struck(600).fallen, isTrue);
  });

  test('a fallen figure that is struck stays fallen', () {
    final fallen = const SnowFigure.standing()
        .struck(600)
        .struck(600)
        .struck(600);
    final half = stepFor(fallen, 1);
    expect(half.struck(600).fallen, isTrue);
    expect(half.struck(600), half);
  });

  test('a late frame moves a figure as a run of short frames does', () {
    final struck = const SnowFigure.standing().struck(600);
    final late = struck.step(2);
    final smooth = stepFor(struck, 2);
    expect(late.angle, closeTo(smooth.angle, 0.01));
    expect(late.hop, closeTo(smooth.hop, 0.01));
    expect(late.stood, closeTo(smooth.stood, 1e-9));
    expect(late.angle.abs(), lessThanOrEqualTo(16));
  });
}
