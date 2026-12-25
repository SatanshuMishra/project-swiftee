import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:swiftie_quiz/domain/engine/season.dart';
import 'package:swiftie_quiz/domain/models/game_types.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/season_controller.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_host.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';
import 'package:swiftie_quiz/ui/seasonal/snowman_picture.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

const _screen = Key('screen');
const _winter = Season(event: SeasonalEvent.winter, strength: 1);
const _frame = Duration(milliseconds: 33);
const _word = 'Pick';
const _wordGap = 6.0;
final DateTime _now = DateTime(2026, 12, 24, 12);

final class _Weather extends SeasonController {
  @override
  Season? build() => _winter;
}

Future<Duration> _wait(
  WidgetTester tester,
  Duration from,
  Duration length,
) async {
  var stamp = from;
  for (var spent = Duration.zero; spent < length; spent += _frame) {
    await tester.pump(_frame);
    stamp += _frame;
  }
  return stamp;
}

void main() {
  testWidgets('a built snowball leaves the words in front of it readable', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer.test(
      overrides: [
        seasonProvider.overrideWith(_Weather.new),
        clockProvider.overrideWithValue(() => _now),
        randomProvider.overrideWithValue(Random(7)),
      ],
    );
    container.read(gameControllerProvider.notifier)
      ..setSeasonalEffects(true)
      ..setPhase(GamePhase.menu);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.dark,
          themeAnimationDuration: Duration.zero,
          home: const Material(
            color: Color(0xFF1A1414),
            animationDuration: Duration.zero,
            child: SeasonalHost(
              screen: KeyedSubtree(
                key: _screen,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned(
                      left: 300,
                      bottom: 14,
                      child: Text(_word, style: TextStyle(fontSize: 14)),
                    ),
                  ],
                ),
              ),
              above: [],
              figures: SnowFigureSize.none,
            ),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: const Offset(5, 5));
    addTearDown(mouse.removePointer);
    var stamp = await _wait(
      tester,
      const Duration(seconds: 1),
      const Duration(seconds: 2),
    );
    final SnowScene scene = SeasonalScope.of(
      tester.element(find.byKey(_screen)),
    )!;
    final word = tester.getRect(find.text(_word));
    expect(scene.text, contains(word));

    const from = Offset(310, 300);
    await mouse.moveTo(from, timeStamp: stamp);
    await mouse.down(from, timeStamp: stamp);
    stamp = await _wait(tester, stamp, const Duration(milliseconds: 1500));
    await mouse.up(timeStamp: stamp);
    for (var i = 0; i < 200 && scene.yard.piles.isEmpty; i++) {
      await tester.pump(_frame);
    }
    expect(scene.yard.piles, hasLength(1));
    await _wait(tester, stamp, const Duration(seconds: 1));

    final built = tester.getRect(find.byType(SnowmanPicture));
    expect(built.overlaps(word), isTrue, reason: '$built stands behind $word');
    final cut = find.ancestor(
      of: find.byType(SnowmanPicture),
      matching: find.byType(ClipPath),
    );
    expect(cut, findsOneWidget);
    final shown = tester
        .widget<ClipPath>(cut)
        .clipper!
        .getClip(tester.getSize(find.byType(SeasonalHost)));
    expect(shown.contains(word.center), isFalse);
    expect(
      shown.contains(word.topLeft - const Offset(_wordGap / 2, _wordGap / 2)),
      isFalse,
    );
    final above = Offset(built.center.dx, word.top - 2 * _wordGap);
    expect(built.contains(above), isTrue, reason: '$above is on $built');
    expect(shown.contains(above), isTrue);

    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });
}
