import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:swiftie_quiz/app/app.dart';
import 'package:swiftie_quiz/domain/models/backup_entry.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/domain/models/track.dart';
import 'package:swiftie_quiz/domain/models/updater.dart';
import 'package:swiftie_quiz/services/audio/audio_engine.dart';
import 'package:swiftie_quiz/services/window/window_controls.dart';
import 'package:swiftie_quiz/state/audio_controller.dart';
import 'package:swiftie_quiz/state/catalog_controller.dart';
import 'package:swiftie_quiz/state/covers.dart';
import 'package:swiftie_quiz/state/edition_provider.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/lyrics_controller.dart';
import 'package:swiftie_quiz/state/persistence_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/updater_controller.dart';
import 'package:swiftie_quiz/ui/chrome/title_bar.dart';
import 'package:swiftie_quiz/ui/overlays/update_badge.dart';

const String _badgeLabel = 'Update available · 0.6.0';
const String _dialogTitle = 'Version 0.6.0 is here';
const String _menuLabel = 'Settings';

final class _LoadedPersistence extends PersistenceController {
  @override
  PersistenceStatus build() => PersistenceStatus.idle;

  @override
  Future<void> load() async => state = PersistenceStatus.loaded;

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
  Future<void> checkForNewReleases() async {}

  @override
  Future<CatalogTracks> loadTrackPool() => Completer<CatalogTracks>().future;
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

final class _RecordedWindowControls implements WindowControls {
  final StreamController<bool> changes = StreamController<bool>.broadcast(
    sync: true,
  );
  List<String> calls = const [];

  Future<void> _record(String call) async => calls = [...calls, call];

  @override
  Future<void> minimize() => _record('minimize');

  @override
  Future<void> toggleMaximize() => _record('toggleMaximize');

  @override
  Future<void> close() => _record('close');

  @override
  Future<bool> isMaximized() async => false;

  @override
  Future<void> startDragging() => _record('startDragging');

  @override
  Future<void> startResizing(WindowEdge edge) =>
      _record('startResizing ${edge.name}');

  @override
  Stream<bool> get maximizedChanges => changes.stream;
}

Future<ProviderContainer> _launch(
  WidgetTester tester,
  TargetPlatform platform,
  _RecordedWindowControls controls,
) async {
  tester.view
    ..physicalSize = const Size(1024, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  addTearDown(controls.changes.close);
  final covers = Directory.systemTemp.createTempSync('swiftie-title-bar-');
  addTearDown(() => covers.deleteSync(recursive: true));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 10, 5, 12)),
        editionProvider.overrideWithValue(Edition.ana),
        randomProvider.overrideWithValue(Random(5)),
        appVersionProvider.overrideWithValue(const AsyncData('0.5.5')),
        httpClientProvider.overrideWithValue(
          MockClient((request) async => http.Response('', 404)),
        ),
        audioEngineProvider.overrideWithValue(_SilentEngine()),
        persistenceControllerProvider.overrideWith(_LoadedPersistence.new),
        coversFolderProvider.overrideWithValue(() => covers),
        catalogControllerProvider.overrideWith(_IdleCatalog.new),
        lyricsControllerProvider.overrideWith(_HeldLyrics.new),
        platformBrightnessProvider.overrideWithValue(() => Brightness.dark),
        windowChromeProvider.overrideWithValue((_, _) async {}),
        renderFailuresProvider.overrideWithValue(RenderFailures()),
        updaterControllerProvider.overrideWith(_QuietUpdater.new),
        titleBarPlatformProvider.overrideWithValue(platform),
        windowControlsProvider.overrideWithValue(controls),
      ],
      child: const SwiftieQuizApp(),
    ),
  );
  await tester.pump();
  final container = ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  );
  container
      .read(gameControllerProvider.notifier)
      .setUpdaterState(
        const UpdaterAvailable(
          manifest: UpdateManifest(
            version: '0.6.0',
            notes: '',
            pubDate: '2026-12-20T12:00:00Z',
          ),
        ),
      );
  await tester.pumpAndSettle();
  return container;
}

void _expectTappable(String label) {
  final nodes = find.semantics.byLabel(label).evaluate();
  expect(nodes, hasLength(1), reason: label);
  expect(
    nodes.single.getSemanticsData().hasAction(SemanticsAction.tap),
    isTrue,
    reason: label,
  );
}

Future<void> _openDialogFromBadge(
  WidgetTester tester,
  ProviderContainer container,
) async {
  expect(find.text(_dialogTitle), findsNothing);
  tester.semantics.tap(find.semantics.byLabel(_badgeLabel));
  await tester.pumpAndSettle();
  expect(container.read(updateDialogOpenProvider), isTrue);
  expect(find.text(_dialogTitle), findsOneWidget);
}

void main() {
  testWidgets('assistive technology works the Windows title bar', (
    tester,
  ) async {
    final controls = _RecordedWindowControls();
    final container = await _launch(tester, TargetPlatform.windows, controls);

    for (final label in [_badgeLabel, 'Minimise', 'Maximise', 'Close']) {
      _expectTappable(label);
    }
    expect(find.semantics.byLabel(_menuLabel).evaluate(), hasLength(1));

    for (final label in ['Minimise', 'Maximise', 'Close']) {
      tester.semantics.tap(find.semantics.byLabel(label));
    }
    await tester.pump();
    expect(controls.calls, ['minimize', 'toggleMaximize', 'close']);

    await _openDialogFromBadge(tester, container);

    _expectTappable('Minimise');
    _expectTappable('Maximise');
    expect(find.semantics.byLabel(_menuLabel).evaluate(), isEmpty);
  });

  testWidgets('assistive technology works the macOS update badge', (
    tester,
  ) async {
    final controls = _RecordedWindowControls();
    final container = await _launch(tester, TargetPlatform.macOS, controls);

    _expectTappable(_badgeLabel);
    expect(find.semantics.byLabel('Minimise').evaluate(), isEmpty);

    await _openDialogFromBadge(tester, container);
  });
}
