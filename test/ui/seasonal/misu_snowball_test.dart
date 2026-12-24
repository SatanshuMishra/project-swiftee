import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/misu_lines.dart';
import 'package:swiftie_quiz/domain/engine/season.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/domain/models/game_types.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/domain/models/track.dart';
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

const _window = Key('window');
const _screen = Key('screen');
const _button = Key('button');
const _winter = Season(event: SeasonalEvent.winter, strength: 1);
const _tick = Duration(milliseconds: 33);
final DateTime _now = DateTime(2026, 12, 10, 12);

typedef _Picture = ({Uint8List pixels, int width});

final class _Weather extends SeasonController {
  @override
  Season? build() => _winter;
}

ProviderContainer _container() {
  final container = ProviderContainer.test(
    overrides: [
      seasonProvider.overrideWith(_Weather.new),
      clockProvider.overrideWithValue(() => _now),
      editionProvider.overrideWithValue(Edition.ana),
      randomProvider.overrideWithValue(Random(11)),
    ],
  );
  container.read(gameControllerProvider.notifier).setSeasonalEffects(true);
  return container;
}

class _Screen extends StatelessWidget {
  const _Screen({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned(
        left: 420,
        top: 300,
        width: 160,
        height: 48,
        child: ElevatedButton(
          key: _button,
          onPressed: onPressed,
          child: const Text('Press'),
        ),
      ),
    ],
  );
}

Widget _app(
  ProviderContainer container, {
  VoidCallback? onPressed,
  SnowFigureSize figures = SnowFigureSize.none,
  bool invites = false,
}) => UncontrolledProviderScope(
  container: container,
  child: MaterialApp(
    theme: AppTheme.dark,
    themeAnimationDuration: Duration.zero,
    home: RepaintBoundary(
      key: _window,
      child: Material(
        color: const Color(0xFF4A4A4A),
        animationDuration: Duration.zero,
        child: SeasonalHost(
          screen: KeyedSubtree(
            key: _screen,
            child: _Screen(onPressed: onPressed ?? () {}),
          ),
          above: const [MisuHost()],
          figures: figures,
          invites: invites,
        ),
      ),
    ),
  ),
);

SnowScene _sceneOf(WidgetTester tester) =>
    SeasonalScope.of(tester.element(find.byKey(_screen)))!;

MisuController _misu(ProviderContainer container) =>
    container.read(misuControllerProvider.notifier);

List<String> _lines(MisuLine kind) => misuLines(
  kind,
  edition: Edition.ana,
  name: displayName(Edition.ana, null),
  now: _now,
);

Future<void> _wait(WidgetTester tester, Duration length) async {
  final end = length.inMicroseconds;
  for (var spent = 0; spent < end; spent += _tick.inMicroseconds) {
    await tester.pump(_tick);
  }
}

Future<_Picture> _picture(WidgetTester tester) async {
  final element = tester.element(find.byKey(_window));
  final result = await tester.runAsync(() async {
    final image = await captureImage(element);
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final width = image.width;
    image.dispose();
    return (pixels: data!.buffer.asUint8List(), width: width);
  });
  return result!;
}

Rect _targetBox(SnowScene scene, SnowTargetKind kind) => scene.sceneRectOf(
  scene.targets.firstWhere((spot) => spot.kind == kind).box,
);

Duration _stamp = Duration.zero;

Future<void> _flick(
  WidgetTester tester,
  TestGesture mouse,
  Offset target, {
  required Offset from,
}) async {
  _stamp += const Duration(seconds: 1);
  await mouse.moveTo(from, timeStamp: _stamp);
  await tester.pump(_tick);
  await mouse.down(from);
  for (var held = 0; held < 19; held++) {
    await tester.pump(_tick);
  }
  final direction = (target - from) / (target - from).distance;
  var at = from;
  for (var step = 0; step < 4; step++) {
    _stamp += const Duration(milliseconds: 16);
    at += direction * 1200 * 0.016;
    await mouse.moveTo(at, timeStamp: _stamp);
  }
  await mouse.up(timeStamp: _stamp);
  await tester.pump();
}

Future<TestGesture> _mouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: const Offset(5, 5));
  addTearDown(mouse.removePointer);
  return mouse;
}

void _sizeWindow(WidgetTester tester) {
  tester.view.physicalSize = const Size(1024, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Track _track() => const Track(
  id: 1000,
  title: 'Placeholder song',
  titleShort: 'Placeholder song',
  duration: 200,
  preview: 'https://previews.test/1000.mp3',
  artist: Artist(id: 12246, name: 'Taylor Swift'),
  album: Album(
    id: 1,
    title: 'Placeholder album',
    coverMedium: 'https://covers.test/1.jpg',
  ),
  trackPosition: 1,
);

void _openSoundQuestion(ProviderContainer container) {
  final track = _track();
  container.read(gameControllerProvider.notifier)
    ..startQuickRound()
    ..startRound(track, [track], [track]);
}

Future<void> _untilMisuThrows(
  WidgetTester tester,
  ProviderContainer container,
  SnowScene scene,
  TestGesture mouse,
) async {
  container.read(gameControllerProvider.notifier).setPhase(GamePhase.menu);
  _misu(container).greet(_now);
  await _wait(tester, const Duration(seconds: 1));
  final cat = _targetBox(scene, SnowTargetKind.misu);
  await _flick(
    tester,
    mouse,
    cat.center,
    from: cat.center - const Offset(170, 0),
  );
  _stamp += _tick;
  await mouse.moveTo(const Offset(300, 200), timeStamp: _stamp);
  for (var i = 0; i < 150 && scene.misuBalls == 0; i++) {
    await tester.pump(_tick);
  }
  expect(scene.misuBalls, 1);
}

List<Offset> _differing(_Picture a, _Picture b) {
  final spots = <Offset>[];
  for (var i = 0; i < a.pixels.length; i += 4) {
    if (a.pixels[i] != b.pixels[i] ||
        a.pixels[i + 1] != b.pixels[i + 1] ||
        a.pixels[i + 2] != b.pixels[i + 2]) {
      final index = i ~/ 4;
      spots.add(Offset(index % a.width + 0.5, index ~/ a.width + 0.5));
    }
  }
  return spots;
}

Future<int> _hintsWith(WidgetTester tester, {required bool invites}) async {
  final container = _container();
  final hints = _lines(MisuLine.snowHint);
  var shown = 0;
  final watching = container.listen(misuControllerProvider, (before, now) {
    final text = now.visit?.text;
    if (text != null && text != before?.visit?.text && hints.contains(text)) {
      shown++;
    }
  });
  container.read(gameControllerProvider.notifier).setPhase(GamePhase.menu);
  await tester.pumpWidget(_app(container, invites: invites));
  _misu(container).greet(_now);
  await _wait(tester, const Duration(seconds: 30));
  watching.close();
  await tester.pumpWidget(const SizedBox());
  container.dispose();
  return shown;
}

void main() {
  testWidgets('a ball flicked at Misu comes back and splats in the middle', (
    tester,
  ) async {
    _sizeWindow(tester);
    final container = _container();
    var presses = 0;
    await tester.pumpWidget(_app(container, onPressed: () => presses++));
    final scene = _sceneOf(tester);
    final mouse = await _mouse(tester);
    container.read(gameControllerProvider.notifier).setPhase(GamePhase.menu);
    _misu(container).greet(_now);
    await _wait(tester, const Duration(seconds: 1));
    expect(container.read(misuControllerProvider).visit, isNotNull);

    final cat = _targetBox(scene, SnowTargetKind.misu);
    await _flick(
      tester,
      mouse,
      cat.center,
      from: cat.center - const Offset(170, 0),
    );
    final button = tester.getCenter(find.byKey(_button));
    _stamp += _tick;
    await mouse.moveTo(button, timeStamp: _stamp);

    var visitEnded = false;
    for (var i = 0; i < 30 && !visitEnded; i++) {
      await tester.pump(_tick);
      visitEnded = container.read(misuControllerProvider).visit == null;
    }
    expect(visitEnded, isTrue, reason: 'the ball never reached Misu');

    String? reply;
    for (var i = 0; i < 60 && reply == null; i++) {
      await tester.pump(_tick);
      reply = container.read(misuControllerProvider).visit?.text;
    }
    expect(_lines(MisuLine.snowHit), contains(reply));

    for (var i = 0; i < 90 && scene.splats.isEmpty; i++) {
      await tester.pump(_tick);
    }
    expect(scene.splats, hasLength(1));
    final splat = scene.splats.single;
    expect((Offset(splat.x, splat.y) - button).distance, greaterThan(20));
    expect(splat.x, inInclusiveRange(1024 * 0.15, 1024 * 0.85));
    expect(splat.y, inInclusiveRange(800 * 0.14, 800 * 0.65 + 4));

    await tester.tap(find.byKey(_button), kind: PointerDeviceKind.mouse);
    await tester.pump();
    expect(presses, 1);

    await _wait(tester, const Duration(milliseconds: 3600));
    expect(scene.splats, isEmpty);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });
  testWidgets('a ball that hits the snow-Misu brings the real one up', (
    tester,
  ) async {
    _sizeWindow(tester);
    final mouse = await _mouse(tester);
    final visits = <String?>[];
    for (final visitsOn in const [true, false]) {
      final container = _container();
      final game = container.read(gameControllerProvider.notifier)
        ..setPhase(GamePhase.menu);
      if (!visitsOn) {
        game.setMisuVisits(MisuVisits.off);
      }
      await tester.pumpWidget(_app(container, figures: SnowFigureSize.large));
      final scene = _sceneOf(tester);
      await _wait(tester, const Duration(seconds: 4));
      expect(container.read(misuControllerProvider).visit, isNull);
      final figure = _targetBox(scene, SnowTargetKind.snowMisu);
      await _flick(
        tester,
        mouse,
        figure.center,
        from: figure.center - const Offset(160, 90),
      );
      var wobbled = false;
      for (var i = 0; i < 40 && !wobbled; i++) {
        await tester.pump(_tick);
        wobbled = scene.figures.any(
          (standing) =>
              standing.kind == SnowFigureKind.snowMisu &&
              standing.figure.moving,
        );
      }
      expect(wobbled, isTrue, reason: 'visits on: $visitsOn');
      await _wait(tester, const Duration(seconds: 1));
      visits.add(container.read(misuControllerProvider).visit?.text);
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    }
    expect(_lines(MisuLine.snowCat), contains(visits.first));
    expect(visits.last, isNull);
  });

  testWidgets('Misu never leaves a splat on the next question', (tester) async {
    _sizeWindow(tester);
    final mouse = await _mouse(tester);
    for (final landed in const [false, true]) {
      final container = _container();
      await tester.pumpWidget(_app(container));
      final scene = _sceneOf(tester);
      await _untilMisuThrows(tester, container, scene, mouse);
      await _wait(tester, const Duration(milliseconds: 260));
      if (landed) {
        for (var i = 0; i < 40 && scene.splats.isEmpty; i++) {
          await tester.pump(_tick);
        }
        expect(scene.splats, hasLength(1));
      }
      final spot = landed
          ? Offset(scene.splats.single.x, scene.splats.single.y)
          : Offset(scene.balls.last.x, scene.balls.last.y);
      final reach = landed
          ? SnowSplat.radius * 1.6
          : scene.balls.last.radius * 1.6;
      await tester.pump();
      final before = await _picture(tester);

      _openSoundQuestion(container);
      await tester.pump();

      expect(scene.misuBalls, 0);
      expect(scene.splats, isEmpty);
      final after = await _picture(tester);
      final changed = _differing(before, after);
      expect(changed, isNotEmpty);
      for (final pixel in changed) {
        expect(
          (pixel - spot).distance,
          lessThanOrEqualTo(reach + 4),
          reason: 'the screen changed at $pixel, away from $spot',
        );
      }
      await tester.pumpWidget(const SizedBox());
      container.dispose();
    }
  });

  testWidgets(
    'Misu is asked to explain snowballs only where they can be thrown',
    (tester) async {
      _sizeWindow(tester);
      expect(await _hintsWith(tester, invites: true), 1);

      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      expect(await _hintsWith(tester, invites: true), 0);
      tester.platformDispatcher.clearAccessibilityFeaturesTestValue();

      expect(await _hintsWith(tester, invites: false), 0);
    },
  );
}
