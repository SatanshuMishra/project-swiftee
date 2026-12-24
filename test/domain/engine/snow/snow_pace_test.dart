import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_pace.dart';

void feed(SnowPace pace, int frames, int milliseconds) {
  for (var count = 0; count < frames; count++) {
    pace.frame(Duration(milliseconds: milliseconds));
  }
}

void main() {
  test('snow redraws thirty times a second and sixty while played with', () {
    final pace = SnowPace();

    expect(pace.quality, SnowQuality.full);
    expect(pace.interval(playing: false), const Duration(milliseconds: 33));
    expect(pace.interval(playing: true), const Duration(milliseconds: 16));
    expect(pace.share, 1);
  });

  test('slow frames thin the snow and then stop it', () {
    final pace = SnowPace();

    feed(pace, 270, 5);

    expect(pace.quality, SnowQuality.thin);
    expect(pace.share, 0.5);
    expect(pace.interval(playing: false), const Duration(milliseconds: 50));
    expect(pace.interval(playing: true), const Duration(milliseconds: 33));

    feed(pace, 270, 7);

    expect(pace.quality, SnowQuality.still);
    expect(pace.share, 0);
  });

  test('a short busy spell changes nothing', () {
    final pace = SnowPace();

    feed(pace, 180, 20);
    feed(pace, 90, 1);
    feed(pace, 180, 20);

    expect(pace.quality, SnowQuality.full);
    expect(pace.share, 1);
  });

  test('frames just under the limit keep the snow as it is', () {
    final pace = SnowPace();

    feed(pace, 270, 4);
    expect(pace.quality, SnowQuality.full);

    feed(pace, 270, 5);
    feed(pace, 270, 6);
    expect(pace.quality, SnowQuality.thin);
  });

  test('a few slow frames in each group count for nothing', () {
    final pace = SnowPace();

    for (var group = 0; group < 3; group++) {
      feed(pace, 40, 30);
      feed(pace, 50, 1);
    }

    expect(pace.quality, SnowQuality.full);
  });

  test('a still pace never comes back and has no redraw interval', () {
    final pace = SnowPace();
    feed(pace, 270, 5);
    feed(pace, 270, 7);

    feed(pace, 900, 1);

    expect(pace.quality, SnowQuality.still);
    expect(() => pace.interval(playing: false), throwsStateError);
  });

  test('a negative frame cost is refused', () {
    final pace = SnowPace();

    expect(
      () => pace.frame(const Duration(milliseconds: -1)),
      throwsArgumentError,
    );
  });
}
