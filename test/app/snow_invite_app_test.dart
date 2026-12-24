import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:swiftie_quiz/app/app.dart';
import 'package:swiftie_quiz/data/save/save_store.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/domain/models/track.dart';
import 'package:swiftie_quiz/services/audio/audio_engine.dart';
import 'package:swiftie_quiz/services/window/window_bounds.dart';
import 'package:swiftie_quiz/state/audio_controller.dart';
import 'package:swiftie_quiz/state/catalog_controller.dart';
import 'package:swiftie_quiz/state/covers.dart';
import 'package:swiftie_quiz/state/edition_provider.dart';
import 'package:swiftie_quiz/state/lyrics_controller.dart';
import 'package:swiftie_quiz/state/persistence_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/updater_controller.dart';
import 'package:swiftie_quiz/ui/overlays/season_invite.dart';
import 'package:swiftie_quiz/ui/overlays/toast_host.dart';
import 'package:swiftie_quiz/ui/screens/main_menu.dart';
import 'package:swiftie_quiz/ui/screens/nickname_screen.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figures.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';

final DateTime _christmasEve = DateTime(2026, 12, 24, 12);

const Duration _frame = Duration(milliseconds: 50);

Map<String, Object?> _versionSevenSaveWithSnowOn() => {
  'version': 7,
  'achievements': <String, Object?>{},
  'stats': {
    'totalCorrect': 3,
    'albumsPlayed': <Object?>[],
    'tracksGuessedPerAlbum': <String, Object?>{},
    'totalLyricsCorrect': 0,
    'nameThaSongCorrect': 0,
    'lyricsOrLieCorrect': 0,
  },
  'settings': {
    'theme': 'dark',
    'volume': 0.5,
    'mediumTimer': 25,
    'hardTimer': 15,
    'misuVisits': 'off',
    'nickname': 'Sam',
    'togetherLink': null,
    'saveCovers': false,
    'seasonalEffects': true,
    'seasonalHints': <Object?>[],
  },
  'updater': {
    'autoCheckEnabled': false,
    'lastCheckedAt': null,
    'skippedVersions': <Object?>[],
    'remindLaterUntil': null,
  },
};

final class _QuietUpdater extends UpdaterController {
  _QuietUpdater(super.ref);

  @override
  Future<void> check({bool manual = false}) async {}
}

final class _IdleCatalog extends CatalogController {
  @override
  CatalogState build() => CatalogState.initial;

  @override
  Future<void> loadCatalogue() async {}

  @override
  Future<CatalogTracks> loadTrackPool() => Completer<CatalogTracks>().future;

  @override
  Future<void> checkForNewReleases() async {}
}

final class _HeldLyrics extends LyricsController {
  _HeldLyrics(super.ref);

  @override
  Future<List<Track>> loadSourceTracks() => Completer<List<Track>>().future;
}

final class _SilentEngine implements AudioEngine {
  @override
  Future<void> shutdown() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName} was not expected');
}

final class _Start {
  _Start(this.tester, {required this.folder, required this.number});

  final WidgetTester tester;
  final Directory folder;
  final int number;

  File get saveFile => File(p.join(folder.path, 'save.json'));

  List<Override> get _overrides => [
    clockProvider.overrideWithValue(() => _christmasEve),
    editionProvider.overrideWithValue(Edition.open),
    randomProvider.overrideWithValue(Random(5)),
    appVersionProvider.overrideWithValue(const AsyncData('0.6.1')),
    httpClientProvider.overrideWithValue(
      MockClient((request) async => http.Response('', 404)),
    ),
    audioEngineProvider.overrideWithValue(_SilentEngine()),
    saveStoreProvider.overrideWithValue(
      SaveStore(saveFile, () => _christmasEve),
    ),
    coversFolderProvider.overrideWithValue(
      () => Directory(p.join(folder.path, 'covers')),
    ),
    catalogControllerProvider.overrideWith(_IdleCatalog.new),
    lyricsControllerProvider.overrideWith(_HeldLyrics.new),
    platformBrightnessProvider.overrideWithValue(() => Brightness.dark),
    windowChromeProvider.overrideWithValue((brightness, background) async {}),
    windowBoundsProvider.overrideWithValue(const Stream<Rect>.empty()),
    updaterControllerProvider.overrideWith(_QuietUpdater.new),
  ];

  ProviderContainer get container =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

  Future<void> launch() async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      ProviderScope(
        key: ValueKey(number),
        overrides: _overrides,
        child: const SwiftieQuizApp(),
      ),
    );
    await tester.pump();
    await _pumpUntil(
      tester,
      'the save to be read',
      () => switch (container.read(persistenceControllerProvider)) {
        PersistenceStatus.loaded || PersistenceStatus.failed => true,
        PersistenceStatus.idle || PersistenceStatus.loading => false,
      },
    );
    expect(
      container.read(persistenceControllerProvider),
      PersistenceStatus.loaded,
    );
    await tester.pump();
    await tester.pump();
  }

  SnowScene? get menuScene =>
      SeasonalScope.of(tester.element(find.byType(MainMenu)));

  Finder get inviteCard => find.descendant(
    of: find.byType(SeasonInvite),
    matching: find.byType(ToastCard),
  );

  Future<void> run(Duration length) async {
    for (var spent = Duration.zero; spent < length; spent += _frame) {
      await tester.pump(_frame);
    }
  }

  Future<Map<String, Object?>> savedOnceItHolds(
    bool Function(Map<String, Object?> save) holds,
  ) async {
    Map<String, Object?>? latest;
    await _pumpUntil(tester, 'the save file to be written', () {
      if (!saveFile.existsSync()) {
        return false;
      }
      final decoded = jsonDecode(saveFile.readAsStringSync());
      if (decoded is! Map<String, Object?>) {
        return false;
      }
      latest = decoded;
      return holds(decoded);
    });
    return latest!;
  }
}

Future<void> _pumpUntil(
  WidgetTester tester,
  String what,
  bool Function() done,
) async {
  for (var tries = 0; tries < 300 && !done(); tries++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(done(), isTrue, reason: 'waited for $what');
}

double _flakeShare(SnowScene scene) => scene.flakes.falling / scene.wanted;

void _expectGroundNearlyFull(SnowScene scene) {
  final amount = scene.ground.amount;
  scene.ground.fill(SnowScene.joiningShare);
  final full = scene.ground.amount;
  expect(full, greaterThan(0));
  expect(amount, greaterThanOrEqualTo(full * 0.95));
}

void main() {
  testWidgets('a fresh start asks before it snows', (tester) async {
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final folders = [
      for (final name in ['fresh', 'from-0-6-0'])
        Directory.systemTemp.createTempSync('snow_invite_$name'),
    ];
    addTearDown(() {
      for (final folder in folders) {
        folder.deleteSync(recursive: true);
      }
    });
    final [freshFolder, oldFolder] = folders;

    final fresh = _Start(tester, folder: freshFolder, number: 1);
    await fresh.launch();
    expect(find.byType(NicknameScreen), findsOneWidget);
    await fresh.run(const Duration(seconds: 1));
    await tester.enterText(find.byType(EditableText), 'Sam');
    await tester.pump();
    await tester.tap(find.text(NicknameScreen.submitLabel));
    await tester.pump();
    await tester.pump();
    expect(find.byType(MainMenu), findsOneWidget);
    await fresh.run(const Duration(seconds: 1));
    expect(fresh.menuScene, isNull);
    expect(fresh.inviteCard, findsOneWidget);

    await tester.tap(fresh.inviteCard);
    await tester.pump();
    await fresh.run(const Duration(milliseconds: 500));
    final gentle = fresh.menuScene!;
    expect(gentle.wanted, greaterThan(0));
    expect(_flakeShare(gentle), lessThanOrEqualTo(0.25));
    expect(fresh.inviteCard, findsNothing);

    await fresh.run(const Duration(milliseconds: 19500));
    expect(fresh.menuScene, same(gentle));
    expect(_flakeShare(gentle), greaterThanOrEqualTo(0.9));
    expect(
      gentle.figures.map((figure) => figure.kind),
      contains(SnowFigureKind.snowMisu),
    );
    expect(gentle.yard.piles, isEmpty);
    final saved = await fresh.savedOnceItHolds(
      (save) => switch (save['settings']) {
        {'seasonalEffects': true, 'nickname': 'Sam'} => true,
        _ => false,
      },
    );
    expect(saved['version'], 8);
    expect((saved['settings']! as Map)['seasonalEffects'], isTrue);
    _expectGroundNearlyFull(gentle);

    final oldSave = File(p.join(oldFolder.path, 'save.json'))
      ..writeAsStringSync(jsonEncode(_versionSevenSaveWithSnowOn()));
    final fromOld = _Start(tester, folder: oldFolder, number: 2);
    expect(fromOld.saveFile.path, oldSave.path);
    await fromOld.launch();
    expect(find.byType(MainMenu), findsOneWidget);
    await fromOld.run(const Duration(seconds: 1));
    expect(fromOld.menuScene, isNull);
    expect(fromOld.inviteCard, findsOneWidget);

    final again = _Start(tester, folder: freshFolder, number: 3);
    await again.launch();
    expect(find.byType(MainMenu), findsOneWidget);
    await again.run(const Duration(seconds: 1));
    final atOnce = again.menuScene!;
    expect(_flakeShare(atOnce), greaterThanOrEqualTo(0.9));
    expect(again.inviteCard, findsNothing);
    _expectGroundNearlyFull(atOnce);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
