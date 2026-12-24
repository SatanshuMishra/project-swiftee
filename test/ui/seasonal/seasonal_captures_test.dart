import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/season.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/domain/models/era.dart';
import 'package:swiftie_quiz/domain/models/game_types.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/domain/models/track.dart';
import 'package:swiftie_quiz/state/catalog_controller.dart';
import 'package:swiftie_quiz/state/edition_provider.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/season_controller.dart';
import 'package:swiftie_quiz/ui/game/answer_list.dart';
import 'package:swiftie_quiz/ui/game/game_top_bar.dart';
import 'package:swiftie_quiz/ui/game/lyric_paper.dart';
import 'package:swiftie_quiz/ui/game/record_player.dart';
import 'package:swiftie_quiz/ui/game/round_heading.dart';
import 'package:swiftie_quiz/ui/misu/misu_host.dart';
import 'package:swiftie_quiz/ui/screens/game_screen.dart';
import 'package:swiftie_quiz/ui/screens/main_menu.dart';
import 'package:swiftie_quiz/ui/screens/round_summary_screen.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_host.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';
import 'package:swiftie_quiz/ui/theme/app_tokens.dart';

import '../large_text.dart';

const _window = Key('window');
const _screen = Key('screen');
const _size = Size(1024, 800);
const _snowLength = Duration(seconds: 6);
const _tick = Duration(milliseconds: 33);
final DateTime _december = DateTime(2026, 12, 10, 12);
final DateTime _lateFebruary = DateTime(2027, 2, 25, 12);

const List<String> _labels = [
  'Placeholder song 1',
  'Placeholder song 2',
  'Placeholder song 3',
  'Placeholder song 4',
];

final class _Weather extends SeasonController {
  _Weather(this._season);

  final Season _season;

  @override
  Season? build() => _season;
}

final class _IdleCatalog extends CatalogController {
  @override
  CatalogState build() => CatalogState.initial;

  @override
  Future<void> loadCatalogue() async {}
}

typedef _Step = Future<void> Function(
  WidgetTester tester,
  ProviderContainer container,
);

typedef _Shot = ({
  String name,
  Widget screen,
  SnowFigureSize figures,
  ThemeData theme,
  DateTime now,
  Edition edition,
  List<Override> overrides,
  _Step? before,
  _Step? after,
});

_Shot _shot(
  String name, {
  required Widget screen,
  required SnowFigureSize figures,
  ThemeData? theme,
  DateTime? now,
  Edition edition = Edition.ana,
  List<Override> overrides = const [],
  _Step? before,
  _Step? after,
}) => (
  name: name,
  screen: screen,
  figures: figures,
  theme: theme ?? AppTheme.dark,
  now: now ?? _december,
  edition: edition,
  overrides: overrides,
  before: before,
  after: after,
);

Future<void> _settleImages(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 60)),
    );
    await tester.pump();
  }
}

Future<File> _take(WidgetTester tester, _Shot shot) async {
  tester.view.physicalSize = _size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.runAsync(loadRealFonts);
  final container = ProviderContainer.test(
    overrides: [
      seasonProvider.overrideWith(() => _Weather(seasonOf(shot.now)!)),
      clockProvider.overrideWithValue(() => shot.now),
      randomProvider.overrideWithValue(Random(2026)),
      editionProvider.overrideWithValue(shot.edition),
      catalogControllerProvider.overrideWith(_IdleCatalog.new),
      ...shot.overrides,
    ],
  );
  container.read(gameControllerProvider.notifier).setProgress(defaultProgress);
  await shot.before?.call(tester, container);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: shot.theme,
        themeAnimationDuration: Duration.zero,
        home: RepaintBoundary(
          key: _window,
          child: Builder(
            builder: (context) => Material(
              color: AppTokens.of(context).bg,
              animationDuration: Duration.zero,
              child: SeasonalHost(
                screen: KeyedSubtree(key: _screen, child: shot.screen),
                above: const [MisuHost()],
                figures: shot.figures,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await shot.after?.call(tester, container);
  await _settleImages(tester);
  final end = _snowLength.inMicroseconds;
  for (var spent = 0; spent < end; spent += _tick.inMicroseconds) {
    await tester.pump(_tick);
  }
  await _settleImages(tester);
  expect(SeasonalScope.of(tester.element(find.byKey(_screen))), isNotNull);
  final element = tester.element(find.byKey(_window));
  final file = File('build/seasonal_captures/${shot.name}.png');
  await tester.runAsync(() async {
    final image = await captureImage(element);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List(), flush: true);
  });
  await tester.pumpWidget(const SizedBox());
  container.dispose();
  return file;
}

Future<void> _capture(WidgetTester tester, _Shot shot) async {
  final file = await _take(tester, shot);
  expect(file.existsSync(), isTrue);
  expect(file.lengthSync(), greaterThan(10000));
}

Future<void> _openMenu(
  WidgetTester tester,
  ProviderContainer container,
) async =>
    container.read(gameControllerProvider.notifier).setPhase(GamePhase.menu);

_Shot _menu(
  String name, {
  ThemeData? theme,
  DateTime? now,
  Edition edition = Edition.ana,
}) => _shot(
  name,
  screen: const MainMenu(),
  figures: SnowFigureSize.large,
  theme: theme,
  now: now,
  edition: edition,
  before: _openMenu,
);

Widget _topBar(String mode) => GameTopBar(
  modeLabel: mode,
  difficultyLabel: 'Medium',
  streak: 3,
  onExit: () {},
  round: 1,
  totalRounds: 10,
);

Widget _answers({required bool answered}) => AnswerList(
  labels: _labels,
  onPick: (_) {},
  answered: answered,
  rightIndex: answered ? 1 : null,
  pickedIndex: answered ? 1 : null,
);

class _SoundStage extends StatelessWidget {
  const _SoundStage(this.answered);

  final ValueListenable<bool> answered;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: answered,
    builder: (context, done, _) => GameStage(
      topBar: _topBar('Name That Song'),
      left: [
        RecordPlayer(
          revealed: done,
          answered: done,
          spinning: false,
          placeholder: Color(
            curatedEras
                .firstWhere((era) => era.key == 'midnights')
                .placeholderArgb,
          ),
        ),
      ],
      right: [
        RoundHeading(
          pre: done ? 'It was ' : "What's playing?",
          song: done ? _labels[1] : '',
          post: done ? '.' : '',
          subline: done ? 'A placeholder cheer.' : 'Take your time.',
        ),
        _answers(answered: done),
      ],
    ),
  );
}

_Shot _round(String name, {ThemeData? theme, bool answered = false}) {
  final done = ValueNotifier(false);
  addTearDown(done.dispose);
  return _shot(
    name,
    screen: _SoundStage(done),
    figures: SnowFigureSize.small,
    theme: theme,
    after: (tester, container) async {
      if (answered) {
        done.value = true;
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }
    },
  );
}

_Shot _lyricsRound(String name) => _shot(
  name,
  screen: GameStage(
    topBar: _topBar('Lyrics · Name That Song'),
    left: const [
      LyricPaper(
        lines: [
          'Placeholder line one',
          'Placeholder line two',
          'Placeholder line three',
          'Placeholder line four',
        ],
      ),
    ],
    right: [
      const RoundHeading(pre: 'Name that song.', subline: 'Take your time.'),
      _answers(answered: false),
    ],
  ),
  figures: SnowFigureSize.small,
);

Track _song(int index) {
  final era = curatedEras[index % curatedEras.length];
  return Track(
    id: 100 + index,
    title: 'Placeholder song ${index + 1}',
    titleShort: 'Placeholder song ${index + 1}',
    duration: 200,
    preview: 'https://previews.test/${100 + index}.mp3',
    artist: const Artist(id: 12246, name: 'Taylor Swift'),
    album: Album(id: era.deezerAlbumId, title: era.eraName, coverMedium: null),
    trackPosition: index + 1,
  );
}

_Shot _summary(String name) => _shot(
  name,
  screen: const RoundSummaryScreen(),
  figures: SnowFigureSize.large,
  before: (tester, container) async {
    final game = container.read(gameControllerProvider.notifier)
      ..startQuickRound();
    for (var index = 0; index < quickRoundLength; index++) {
      if (index < 7) {
        game.answerCorrect(_song(index));
      } else {
        game.answerIncorrect(_song(index));
      }
    }
    game.finishQuickRound();
  },
);

void main() {
  testWidgets('menu dark capture', (tester) async {
    await _capture(tester, _menu('menu-dark'));
  });

  testWidgets('menu light capture', (tester) async {
    await _capture(
      tester,
      _menu('menu-light', theme: AppTheme.light, edition: Edition.open),
    );
  });

  testWidgets('menu melting dark capture', (tester) async {
    await _capture(tester, _menu('menu-melting-dark', now: _lateFebruary));
  });

  testWidgets('menu still dark capture', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await _capture(tester, _menu('menu-still-dark'));
  });

  testWidgets('round dark capture', (tester) async {
    await _capture(tester, _round('round-dark'));
  });

  testWidgets('round light capture', (tester) async {
    await _capture(tester, _round('round-light', theme: AppTheme.light));
  });

  testWidgets('round answered dark capture', (tester) async {
    await _capture(tester, _round('round-answered-dark', answered: true));
  });

  testWidgets('lyrics round dark capture', (tester) async {
    await _capture(tester, _lyricsRound('lyrics-round-dark'));
  });

  testWidgets('summary dark capture', (tester) async {
    await _capture(tester, _summary('summary-dark'));
  });
}
