import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/domain/models/era.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/domain/models/track.dart';
import 'package:swiftie_quiz/state/catalog_controller.dart';
import 'package:swiftie_quiz/state/edition_provider.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/misu_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/ui/cat/cat_icon.dart';
import 'package:swiftie_quiz/ui/game/answer_list.dart';
import 'package:swiftie_quiz/ui/game/lyric_paper.dart';
import 'package:swiftie_quiz/ui/kit/arrow_row.dart';
import 'package:swiftie_quiz/ui/misu/misu_host.dart';
import 'package:swiftie_quiz/ui/kit/vinyl.dart';
import 'package:swiftie_quiz/ui/screens/main_menu.dart';
import 'package:swiftie_quiz/ui/screens/round_summary_screen.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_ledge.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

const _window = Key('window');

typedef _Picture = ({Uint8List pixels, int width});

void _sizeWindow(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _framed(Widget child, {ProviderContainer? container}) {
  final app = MaterialApp(
    theme: AppTheme.dark,
    themeAnimationDuration: Duration.zero,
    home: RepaintBoundary(
      key: _window,
      child: Material(child: child),
    ),
  );
  return container == null
      ? ProviderScope(child: app)
      : UncontrolledProviderScope(container: container, child: app);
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

List<Offset> _differing(_Picture a, _Picture b) {
  expect(a.pixels.length, b.pixels.length);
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

final class _Ledge {
  const _Ledge(this.widget, this.render, this.edge);

  final SnowLedge widget;
  final RenderBox render;
  final SnowLedgeEdge edge;

  bool holds(Offset spot) {
    final local = render.globalToLocal(spot);
    final x = local.dx - widget.inset;
    final bank = edge.bank;
    if (x < -1 || x > bank.width + 1 || x < edge.visibleFrom - 1) {
      return false;
    }
    final top = bank.edgeAt(x.clamp(0, bank.width));
    return local.dy >= top - widget.cap * 1.25 - 1 && local.dy <= top + 3;
  }
}

List<_Ledge> _ledgesOf(WidgetTester tester, SnowScene scene) => [
  for (final element in find.byType(SnowLedge).evaluate())
    () {
      final render = element.renderObject! as RenderBox;
      final rect = tester.getRect(find.byElementPredicate((e) => e == element));
      final edge = scene.ledges.singleWhere(
        (edge) => (edge.box.center - rect.center).distance < 0.5,
      );
      return _Ledge(element.widget as SnowLedge, render, edge);
    }(),
];

List<Rect> _textBoxes(WidgetTester tester) {
  final boxes = <Rect>[];
  void visit(RenderObject object) {
    if (object is RenderParagraph && object.hasSize) {
      boxes.add(
        MatrixUtils.transformRect(
          object.getTransformTo(null),
          Offset.zero & object.size,
        ),
      );
    }
    object.visitChildren(visit);
  }

  visit(tester.binding.renderViews.first);
  return boxes;
}

Future<List<Offset>> _snow(
  WidgetTester tester,
  Widget Function(SnowScene? scene) build,
  SnowScene scene,
) async {
  await tester.pumpWidget(build(scene));
  await tester.pump();
  final snowy = await _picture(tester);
  final snowyTexts = _textBoxes(tester);
  await tester.pumpWidget(build(null));
  final plain = await _picture(tester);
  expect(_textBoxes(tester), snowyTexts);
  await tester.pumpWidget(build(scene));
  await tester.pump();
  return _differing(snowy, plain);
}

void _expectSnowOnlyOnEdges(
  WidgetTester tester,
  SnowScene scene,
  List<Offset> snow, {
  int least = 8,
}) {
  final ledges = _ledgesOf(tester, scene);
  expect(ledges, isNotEmpty);
  final counts = List.filled(ledges.length, 0);
  final texts = _textBoxes(tester);
  for (final spot in snow) {
    var held = false;
    for (final (index, ledge) in ledges.indexed) {
      if (ledge.holds(spot)) {
        counts[index]++;
        held = true;
      }
    }
    expect(held, isTrue, reason: 'snow at $spot lies on no edge');
    for (final text in texts) {
      expect(
        text.deflate(0.5).contains(spot),
        isFalse,
        reason: 'snow at $spot covers the words in $text',
      );
    }
  }
  final window = Offset.zero & tester.view.physicalSize;
  for (final (index, ledge) in ledges.indexed) {
    final box = ledge.edge.box;
    if (box.top - ledge.widget.cap < 0 || box.top + 2 > window.bottom) {
      continue;
    }
    expect(
      counts[index],
      greaterThanOrEqualTo(least),
      reason: 'the edge at ${ledge.edge.box} carries no snow',
    );
  }
}

class _QuietMisu extends MisuController {
  @override
  void greet(DateTime now) => state = state.copyWith(greeted: true);
}

class _VisitingMisu extends MisuController {
  @override
  MisuState build() => const MisuState();

  @override
  void cover({required bool covered}) {}

  void show(MisuVisit visit) => state = state.copyWith(visit: visit);

  @override
  void dismiss() => state = state.copyWith(visit: null);
}

class _IdleCatalog extends CatalogController {
  @override
  CatalogState build() => CatalogState.initial;

  @override
  Future<void> loadCatalogue() async {}
}

void main() {
  testWidgets('snow lies on the menu edges and covers no words', (
    tester,
  ) async {
    for (final edition in Edition.values) {
      for (final size in const [Size(1024, 800), Size(686, 571)]) {
        _sizeWindow(tester, size);
        final container = ProviderContainer.test(
          overrides: [
            editionProvider.overrideWithValue(edition),
            clockProvider.overrideWithValue(() => DateTime(2026, 10, 6, 20)),
            misuControllerProvider.overrideWith(_QuietMisu.new),
            catalogControllerProvider.overrideWith(_IdleCatalog.new),
          ],
        );
        container
            .read(gameControllerProvider.notifier)
            .setProgress(defaultProgress);
        final scene = SnowScene(random: Random(3))
          ..resize(size)
          ..begin(gently: false);
        addTearDown(scene.dispose);
        Widget build(SnowScene? shown) => _framed(
          SeasonalScope(scene: shown, child: const MainMenu()),
          container: container,
        );
        await tester.pumpWidget(build(scene));
        await tester.pump(const Duration(seconds: 3));
        final places = {
          for (final finder in [
            find.byType(ArrowRow),
            find.byType(VinylDisc),
            find.byType(AlbumSleeve),
            find.byType(CatIcon),
          ])
            for (final element in finder.evaluate())
              element: tester.getRect(
                find.byElementPredicate((e) => e == element),
              ),
        };
        final snow = await _snow(tester, build, scene);
        _expectSnowOnlyOnEdges(tester, scene, snow);
        final ledges = _ledgesOf(tester, scene);
        final rows = find.byType(ArrowRow).evaluate().length;
        final ears = edition == Edition.ana ? 1 : 0;
        expect(ledges.length, rows * 2 + 2 + ears);
        expect(
          ledges.where((ledge) => ledge.widget.shape == SnowShape.ears).length,
          ears,
        );
        await tester.pumpWidget(build(null));
        for (final MapEntry(key: element, value: rect) in places.entries) {
          expect(
            tester.getRect(find.byElementPredicate((e) => e == element)),
            rect,
          );
        }
        await tester.pumpWidget(const SizedBox());
        container.dispose();
      }
    }
  });

  testWidgets('snow lies on answers and lyric papers and covers no words', (
    tester,
  ) async {
    const size = Size(1024, 800);
    _sizeWindow(tester, size);
    final scene = SnowScene(random: Random(4))
      ..resize(size)
      ..begin(gently: false);
    addTearDown(scene.dispose);
    final picks = <int>[];
    const labels = ['First choice', 'Second choice', 'Third choice', 'Fourth'];

    Widget answers({required bool answered}) => Padding(
      padding: const EdgeInsets.all(40),
      child: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnswerList(
              labels: labels,
              onPick: picks.add,
              answered: answered,
              rightIndex: answered ? 1 : null,
              pickedIndex: answered ? 2 : null,
            ),
            const SizedBox(height: 40),
            RealFakeButtons(onPick: (_) {}, answered: answered),
          ],
        ),
      ),
    );

    for (final answered in const [false, true]) {
      Widget build(SnowScene? shown) => _framed(
        SeasonalScope(
          scene: shown,
          child: Align(
            alignment: Alignment.topLeft,
            child: answers(answered: answered),
          ),
        ),
      );
      final snow = await _snow(tester, build, scene);
      _expectSnowOnlyOnEdges(tester, scene, snow);
      expect(_ledgesOf(tester, scene).length, 6);
    }

    Widget paper(SnowScene? shown) => _framed(
      SeasonalScope(
        scene: shown,
        child: const Center(
          child: LyricPaper(
            lines: ['First line', 'Second line', 'Third line', 'Fourth line'],
          ),
        ),
      ),
    );
    final paperSnow = await _snow(tester, paper, scene);
    _expectSnowOnlyOnEdges(tester, scene, paperSnow);
    final paperLedge = _ledgesOf(tester, scene).single;
    final left = paperLedge.render.localToGlobal(const Offset(40, 0));
    final right = paperLedge.render.localToGlobal(
      Offset(paperLedge.render.size.width - 40, 0),
    );
    expect(left.dy, greaterThan(right.dy + 4));
    final leftSnow = paperSnow.where((spot) => (spot.dx - left.dx).abs() < 2);
    final rightSnow = paperSnow.where((spot) => (spot.dx - right.dx).abs() < 2);
    expect(leftSnow, isNotEmpty);
    expect(rightSnow, isNotEmpty);
    expect(
      leftSnow.map((spot) => spot.dy).reduce(max),
      greaterThan(rightSnow.map((spot) => spot.dy).reduce(max) + 4),
    );

    Widget idle(SnowScene? shown) => _framed(
      SeasonalScope(
        scene: shown,
        child: Align(
          alignment: Alignment.topLeft,
          child: answers(answered: false),
        ),
      ),
    );
    await tester.pumpWidget(idle(scene));
    await tester.pump();
    final second = tester.getRect(find.byType(AnswerButton).at(1));
    await tester.tapAt(Offset(second.center.dx, second.top + 1));
    await tester.pump(const Duration(milliseconds: 300));
    expect(picks, [1]);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('snow lies on the covers of the round summary', (tester) async {
    const size = Size(1024, 800);
    _sizeWindow(tester, size);
    final red = curatedEras.firstWhere((era) => era.key == 'red');
    final container = ProviderContainer.test(
      overrides: [
        misuControllerProvider.overrideWith(_QuietMisu.new),
        clockProvider.overrideWithValue(() => DateTime(2026, 10, 6, 20)),
      ],
    );
    final game = container.read(gameControllerProvider.notifier)
      ..startQuickRound();
    for (var index = 0; index < quickRoundLength; index++) {
      final track = Track(
        id: 1000 + index,
        title: 'Song ${index + 1}',
        titleShort: 'Song ${index + 1}',
        duration: 200,
        preview: 'https://previews.test/$index.mp3',
        artist: const Artist(id: 12246, name: 'Taylor Swift'),
        album: Album(
          id: red.deezerAlbumId,
          title: red.eraName,
          coverMedium: 'https://covers.test/red/$index.jpg',
        ),
        trackPosition: index + 1,
      );
      if (index < 7) {
        game.answerCorrect(track);
      } else {
        game.answerIncorrect(track);
      }
    }
    game.finishQuickRound();
    final scene = SnowScene(random: Random(8))
      ..resize(size)
      ..begin(gently: false);
    addTearDown(scene.dispose);
    Widget build(SnowScene? shown) => _framed(
      SeasonalScope(scene: shown, child: const RoundSummaryScreen()),
      container: container,
    );
    await tester.pumpWidget(build(scene));
    await tester.pump(const Duration(seconds: 2));
    final snow = await _snow(tester, build, scene);
    final ledges = _ledgesOf(tester, scene);
    expect(ledges.length, 7);
    expect(
      ledges.every((ledge) => ledge.widget.shape == SnowShape.flat),
      isTrue,
    );
    _expectSnowOnlyOnEdges(tester, scene, snow);
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });

  testWidgets('snow lies on Misu and his bubble', (tester) async {
    const size = Size(1200, 800);
    _sizeWindow(tester, size);
    final scene = SnowScene(random: Random(9))
      ..resize(size)
      ..begin(gently: false);
    addTearDown(scene.dispose);
    final misu = _VisitingMisu();
    final container = ProviderContainer.test(
      overrides: [misuControllerProvider.overrideWith(() => misu)],
    );
    Widget build(SnowScene? shown) => _framed(
      SeasonalScope(scene: shown, child: const MisuHost()),
      container: container,
    );
    await tester.pumpWidget(build(scene));
    for (final side in MisuSide.values) {
      misu.show(
        MisuVisit(text: 'A short placeholder remark', side: side, long: false),
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final snow = await _snow(tester, build, scene);
      final ledges = _ledgesOf(tester, scene);
      expect(ledges.map((ledge) => ledge.widget.shape).toSet(), {
        SnowShape.ears,
        SnowShape.flat,
      });
      _expectSnowOnlyOnEdges(tester, scene, snow);
      expect(scene.targets.single.kind, SnowTargetKind.misu);
      expect(scene.targets.single.active, isTrue);
      misu.dismiss();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(scene.ledges, isEmpty);
      expect(scene.targets, isEmpty);
      expect(await _snow(tester, build, scene), isEmpty);
    }
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });
}
