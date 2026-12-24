import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/misu_lines.dart';
import 'package:swiftie_quiz/domain/engine/season.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/domain/models/game_types.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/state/edition_provider.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/misu_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/season_controller.dart';
import 'package:swiftie_quiz/ui/misu/misu_host.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_host.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figures.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

const _screen = Key('screen');
const _winter = Season(event: SeasonalEvent.winter, strength: 1);
const _frame = Duration(milliseconds: 33);
final DateTime _now = DateTime(2026, 12, 24, 12);

const Map<Edition, String> _hints = {
  Edition.ana:
      'Hold to roll a snowball. Drop it to build, flick it to throw. '
      'Not at me, Ana.',
  Edition.open:
      'Hold to roll a snowball. Drop it to build, flick it to throw. '
      'Not at Misu.',
};

final class _Weather extends SeasonController {
  @override
  Season? build() => _winter;
}

ProviderContainer _container(Edition edition) {
  final container = ProviderContainer.test(
    overrides: [
      seasonProvider.overrideWith(_Weather.new),
      clockProvider.overrideWithValue(() => _now),
      editionProvider.overrideWithValue(edition),
      randomProvider.overrideWithValue(Random(7)),
    ],
  );
  container.read(gameControllerProvider.notifier)
    ..setSeasonalEffects(true)
    ..setMisuVisits(MisuVisits.often)
    ..setPhase(GamePhase.menu);
  return container;
}

Widget _app(
  ProviderContainer container, {
  SnowFigureSize figures = SnowFigureSize.none,
  bool invites = false,
}) => UncontrolledProviderScope(
  container: container,
  child: MaterialApp(
    theme: AppTheme.dark,
    themeAnimationDuration: Duration.zero,
    home: Material(
      color: const Color(0xFF4A4A4A),
      animationDuration: Duration.zero,
      child: SeasonalHost(
        screen: const KeyedSubtree(key: _screen, child: SizedBox.expand()),
        above: const [MisuHost()],
        figures: figures,
        invites: invites,
      ),
    ),
  ),
);

SnowScene _sceneOf(WidgetTester tester) =>
    SeasonalScope.of(tester.element(find.byKey(_screen)))!;

MisuState _misu(ProviderContainer container) =>
    container.read(misuControllerProvider);

final class _Hand {
  _Hand(this.tester, this.mouse);

  final WidgetTester tester;
  final TestGesture mouse;
  Duration stamp = const Duration(seconds: 1);

  Future<void> wait(Duration length) async {
    final end = length.inMicroseconds;
    for (var spent = 0; spent < end; spent += _frame.inMicroseconds) {
      await tester.pump(_frame);
      stamp += _frame;
    }
  }

  Future<void> until(bool Function() done, Duration longest) async {
    final end = longest.inMicroseconds;
    for (
      var spent = 0;
      spent < end && !done();
      spent += _frame.inMicroseconds
    ) {
      await tester.pump(_frame);
      stamp += _frame;
    }
    expect(done(), isTrue, reason: 'waited $longest');
  }

  Future<void> drop(Offset at, Duration held) async {
    await mouse.moveTo(at, timeStamp: stamp);
    await mouse.down(at, timeStamp: stamp);
    await wait(held);
    await mouse.up(timeStamp: stamp);
    await tester.pump();
  }

  Future<void> flick(Offset target, {required Offset from}) async {
    await mouse.moveTo(from, timeStamp: stamp);
    await mouse.down(from, timeStamp: stamp);
    await wait(const Duration(milliseconds: 600));
    final direction = (target - from) / (target - from).distance;
    var at = from;
    for (var step = 0; step < 4; step++) {
      stamp += const Duration(milliseconds: 16);
      at += direction * 1200 * 0.016;
      await mouse.moveTo(at, timeStamp: stamp);
    }
    await mouse.up(timeStamp: stamp);
    await tester.pump();
  }
}

Future<_Hand> _hand(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: const Offset(5, 5));
  addTearDown(mouse.removePointer);
  return _Hand(tester, mouse);
}

StandingFigure _snowMisu(SnowScene scene) => scene.figures.singleWhere(
  (standing) => standing.kind == SnowFigureKind.snowMisu,
);

Rect _targetBox(SnowScene scene, SnowTargetKind kind) => scene.sceneRectOf(
  scene.targets.firstWhere((spot) => spot.kind == kind).box,
);

void main() {
  testWidgets(
    'Misu explains the new gesture, minds his snow twin and throws back '
    'somewhere new',
    (tester) async {
      tester.view.physicalSize = const Size(1024, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final hand = await _hand(tester);

      for (final edition in Edition.values) {
        final container = _container(edition);
        expect(
          container
              .read(gameControllerProvider)
              .progress
              .settings
              .seasonalHints,
          isNot(contains('winter')),
        );
        container.read(misuControllerProvider.notifier)
          ..greet(_now)
          ..dismiss();
        expect(_misu(container).visit, isNull);
        await tester.pumpWidget(_app(container, invites: true));
        await hand.until(
          () => _misu(container).visit != null,
          const Duration(seconds: 30),
        );
        expect(
          _misu(container).visit!.text,
          _hints[edition],
          reason: '$edition',
        );
        expect(
          container
              .read(gameControllerProvider)
              .progress
              .settings
              .seasonalHints,
          contains('winter'),
        );
        await tester.pumpWidget(const SizedBox());
        container.dispose();
      }

      final twin = _container(Edition.ana);
      final twinLines = misuLines(
        MisuLine.snowCat,
        edition: Edition.ana,
        name: displayName(Edition.ana, null),
        now: _now,
      );
      await tester.pumpWidget(_app(twin, figures: SnowFigureSize.large));
      final scene = _sceneOf(tester);
      await hand.until(
        () => scene.figures.isNotEmpty && _snowMisu(scene).figure.complete,
        const Duration(seconds: 10),
      );
      expect(_misu(twin).visit, isNull);
      final box = _snowMisu(scene).box;
      final above = box.center - const Offset(0, 300);
      for (var drop = 1; drop <= 3; drop++) {
        await hand.drop(above, const Duration(seconds: 1));
        await hand.wait(const Duration(seconds: 4));
        if (drop == 1) {
          expect(twinLines, contains(_misu(twin).visit?.text));
          expect(_snowMisu(scene).figure.hits, 1);
          expect(scene.yard.piles, isEmpty);
        }
      }
      expect(_snowMisu(scene).figure.fallen, isTrue);
      expect(scene.yard.piles, isEmpty);
      await hand.wait(const Duration(seconds: 12));
      expect(_snowMisu(scene).figure.fallen, isFalse);
      expect(_snowMisu(scene).figure.hits, 0);
      await tester.pumpWidget(const SizedBox());
      twin.dispose();

      final thrower = _container(Edition.ana);
      await tester.pumpWidget(_app(thrower));
      final play = _sceneOf(tester);
      thrower.read(misuControllerProvider.notifier).greet(_now);
      await hand.until(
        () => _misu(thrower).visit != null,
        const Duration(seconds: 2),
      );
      final splats = <Offset>[];
      for (var flick = 0; flick < 3; flick++) {
        await hand.until(
          () => _misu(thrower).visit != null && play.misuBalls == 0,
          const Duration(seconds: 10),
        );
        await hand.wait(const Duration(seconds: 1));
        expect(_misu(thrower).visit, isNotNull);
        final cat = _targetBox(play, SnowTargetKind.misu);
        await hand.flick(cat.center, from: cat.center - const Offset(170, 0));
        await hand.until(() => play.misuBalls == 1, const Duration(seconds: 6));
        await hand.until(() => play.misuBalls == 0, const Duration(seconds: 2));
        splats.add(Offset(play.splats.last.x, play.splats.last.y));
      }
      expect(splats, hasLength(3));
      for (var i = 0; i < splats.length; i++) {
        expect(splats[i].dx, inInclusiveRange(153, 871), reason: 'splat $i');
        expect(splats[i].dy, inInclusiveRange(112, 520), reason: 'splat $i');
        if (i > 0) {
          expect(
            (splats[i] - splats[i - 1]).distance,
            greaterThanOrEqualTo(180),
            reason: 'splat $i',
          );
        }
      }
      await tester.pumpWidget(const SizedBox());
      thrower.dispose();
    },
  );
}
