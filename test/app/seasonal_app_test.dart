import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:swiftie_quiz/app/app.dart';
import 'package:swiftie_quiz/domain/models/backup_entry.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/domain/models/game_types.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/domain/models/track.dart';
import 'package:swiftie_quiz/services/audio/audio_engine.dart';
import 'package:swiftie_quiz/services/window/window_bounds.dart';
import 'package:swiftie_quiz/state/audio_controller.dart';
import 'package:swiftie_quiz/state/catalog_controller.dart';
import 'package:swiftie_quiz/state/covers.dart';
import 'package:swiftie_quiz/state/edition_provider.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/lyrics_controller.dart';
import 'package:swiftie_quiz/state/persistence_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/updater_controller.dart';
import 'package:swiftie_quiz/ui/screens/album_grid.dart';
import 'package:swiftie_quiz/ui/screens/main_menu.dart';
import 'package:swiftie_quiz/ui/screens/record_shelf_screen.dart';
import 'package:swiftie_quiz/ui/screens/settings_screen.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_ledge.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';

final DateTime _inWinter = DateTime(2026, 12, 10, 12);
final DateTime _inAutumn = DateTime(2026, 10, 5, 12);

final GameProgress _saved = defaultProgress.copyWith(
  settings: defaultProgress.settings.copyWith(
    misuVisits: MisuVisits.off,
    seasonalEffects: true,
  ),
);

final class _SnowTimers {
  final List<({Timer timer, String origin})> _made = [];

  Iterable<Timer> get running => _made
      .where((made) => made.timer.isActive && made.origin.contains(_snowCode))
      .map((made) => made.timer);

  Future<void> watch(Future<void> Function() body) => runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      createTimer: (self, parent, zone, duration, callback) =>
          _keep(parent.createTimer(zone, duration, callback)),
      createPeriodicTimer: (self, parent, zone, period, callback) =>
          _keep(parent.createPeriodicTimer(zone, period, callback)),
    ),
  );

  Timer _keep(Timer timer) {
    _made.add((timer: timer, origin: StackTrace.current.toString()));
    return timer;
  }
}

const _snowCode = 'package:swiftie_quiz/ui/seasonal/';

final class _LoadedSave extends PersistenceController {
  @override
  PersistenceStatus build() => PersistenceStatus.idle;

  @override
  Future<void> load() async {
    state = PersistenceStatus.loaded;
    ref.read(gameControllerProvider.notifier).setProgress(_saved);
  }

  @override
  Future<List<BackupEntry>> listBackups() async => const [];
}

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

final class _App {
  _App(this.tester, {required this.now, this.edition = Edition.ana});

  final WidgetTester tester;
  final DateTime now;
  final Edition edition;

  List<Override> get _overrides => [
    clockProvider.overrideWithValue(() => now),
    editionProvider.overrideWithValue(edition),
    randomProvider.overrideWithValue(Random(5)),
    appVersionProvider.overrideWithValue(const AsyncData('0.3.0')),
    httpClientProvider.overrideWithValue(
      MockClient((request) async => http.Response('', 404)),
    ),
    audioEngineProvider.overrideWithValue(_SilentEngine()),
    persistenceControllerProvider.overrideWith(_LoadedSave.new),
    progressSaverProvider.overrideWithValue((progress) async {}),
    coversFolderProvider.overrideWithValue(
      () => Directory('${Directory.systemTemp.path}/swiftie-test-no-covers'),
    ),
    catalogControllerProvider.overrideWith(_IdleCatalog.new),
    lyricsControllerProvider.overrideWith(_HeldLyrics.new),
    platformBrightnessProvider.overrideWithValue(() => Brightness.dark),
    windowChromeProvider.overrideWithValue((brightness, background) async {}),
    windowBoundsProvider.overrideWithValue(const Stream<Rect>.empty()),
    updaterControllerProvider.overrideWith(_QuietUpdater.new),
  ];

  Future<void> launch() async {
    tester.view.physicalSize = const Size(1024, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(overrides: _overrides, child: const SwiftieQuizApp()),
    );
    await tester.pump();
    await tester.pump();
  }

  ProviderContainer get container =>
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

  Future<void> show(GamePhase phase) async {
    container.read(gameControllerProvider.notifier).setPhase(phase);
    await tester.pump();
    await tester.pump();
  }

  SnowScene? sceneOver(Type screen) =>
      SeasonalScope.of(tester.element(find.byType(screen)));
}

Future<void> _snowFor(
  WidgetTester tester,
  SnowScene scene,
  Duration length,
) async {
  final end = length.inMicroseconds;
  for (var spent = 0; spent < end; spent += 33000) {
    await tester.pump(const Duration(milliseconds: 33));
    expect(
      scene.flakes.falling,
      scene.flakes.wanted,
      reason: 'the snowfall faltered',
    );
  }
}

void _expectEdgesOfScreen(WidgetTester tester, SnowScene scene) {
  final ledges = find.byType(SnowLedge).evaluate().toList();
  expect(scene.ledges, hasLength(ledges.length));
  expect(scene.ledges, isNotEmpty);
  for (final edge in scene.ledges) {
    expect(edge.box.isEmpty, isFalse);
  }
}

final _editions = ValueVariant<Edition>(Edition.values.toSet());

void main() {
  testWidgets('out of season the app has no snow', (tester) async {
    final app = _App(tester, now: _inAutumn);
    await app.launch();
    await app.show(GamePhase.menu);

    expect(find.byType(MainMenu), findsOneWidget);
    expect(app.sceneOver(MainMenu), isNull);
  });

  testWidgets('snow follows the app from screen to screen in both editions', (
    tester,
  ) async {
    final app = _App(tester, now: _inWinter, edition: _editions.currentValue!);
    await app.launch();
    await app.show(GamePhase.menu);
    final scene = app.sceneOver(MainMenu)!;
    await _snowFor(tester, scene, const Duration(seconds: 1));
    _expectEdgesOfScreen(tester, scene);
    final firstEdges = scene.ledges.toSet();

    for (final (phase, screen) in const [
      (GamePhase.albumSelect, AlbumGrid),
      (GamePhase.settings, SettingsScreen),
      (GamePhase.recordShelf, RecordShelfScreen),
    ]) {
      await app.show(phase);
      expect(app.sceneOver(screen), same(scene), reason: '$screen');
      await _snowFor(tester, scene, const Duration(seconds: 1));
      expect(scene.ledges, isEmpty, reason: 'edges left on $screen');
    }

    await app.show(GamePhase.menu);
    expect(app.sceneOver(MainMenu), same(scene));
    await _snowFor(tester, scene, const Duration(seconds: 1));
    _expectEdgesOfScreen(tester, scene);
    expect(scene.ledges.toSet().intersection(firstEdges), isEmpty);
  }, variant: _editions);

  testWidgets('turning seasonal effects off in Settings clears the snow', (
    tester,
  ) async {
    final timers = _SnowTimers();
    await timers.watch(() async {
      final app = _App(tester, now: _inWinter);
      await app.launch();
      await app.show(GamePhase.settings);
      final scene = app.sceneOver(SettingsScreen)!;
      await _snowFor(tester, scene, const Duration(seconds: 1));
      final steps = scene.steps;
      expect(timers.running, isNotEmpty);

      await tester.ensureVisible(find.text(SettingsScreen.seasonalTitle));
      await tester.pump();
      await tester.tap(find.text(SettingsScreen.seasonalTitle));
      await tester.pump();
      await tester.pump();

      expect(app.sceneOver(SettingsScreen), isNull);
      await app.show(GamePhase.menu);
      expect(app.sceneOver(MainMenu), isNull);
      expect(find.byType(SnowLedge), findsWidgets);
      await tester.pump(const Duration(seconds: 5));
      expect(scene.steps, steps);
      expect(timers.running, isEmpty);
    });
  });
}
