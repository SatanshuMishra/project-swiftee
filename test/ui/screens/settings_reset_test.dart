import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:swiftie_quiz/data/save/save_store.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/state/edition_provider.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/persistence_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/toast_controller.dart';
import 'package:swiftie_quiz/ui/kit/confirm_dialog.dart';
import 'package:swiftie_quiz/ui/screens/settings_screen.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

const String recordId = 'first_meow';

const AchievementState record = AchievementState(
  unlocked: true,
  unlockedAt: '2026-10-01T12:00:00.000Z',
);

GameProgress withCorrect(GameProgress progress, int totalCorrect) => progress
    .copyWith(stats: progress.stats.copyWith(totalCorrect: totalCorrect));

final GameProgress savedGame = withCorrect(
  defaultProgress.copyWith(achievements: {recordId: record}),
  41,
);

typedef ResetHarness = ({ProviderContainer container, Directory folder});

Finder inDialog(String text) =>
    find.descendant(of: find.byType(ConfirmDialog), matching: find.text(text));

Future<void> pumpUntil(WidgetTester tester, bool Function() done) async {
  for (var step = 0; step < 300 && !done(); step++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pump();
  }
  expect(done(), isTrue);
}

Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<ResetHarness> pumpSettingsOverSave(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1024, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final folder = Directory.systemTemp.createTempSync('settings_reset_');
  addTearDown(() {
    Process.runSync('chmod', ['755', folder.path]);
    folder.deleteSync(recursive: true);
  });
  final saveFile = File(p.join(folder.path, 'save.json'))
    ..writeAsStringSync(jsonEncode(savedGame.toJson()));
  final container = ProviderContainer.test(
    overrides: [
      editionProvider.overrideWithValue(Edition.ana),
      saveStoreProvider.overrideWithValue(SaveStore(saveFile, DateTime.now)),
      appVersionProvider.overrideWithValue(const AsyncData('0.5.5')),
    ],
  );
  final persistence = container.read(persistenceControllerProvider.notifier);
  final loading = persistence.load();
  await pumpUntil(
    tester,
    () =>
        container.read(persistenceControllerProvider) !=
        PersistenceStatus.loading,
  );
  await loading;
  expect(
    container.read(persistenceControllerProvider),
    PersistenceStatus.loaded,
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: AppTheme.dark, home: const SettingsScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return (container: container, folder: folder);
}

GameProgress progressOf(ProviderContainer container) =>
    container.read(gameControllerProvider).progress;

String? toastOf(ProviderContainer container) =>
    container.read(toastControllerProvider);

List<File> backupFiles(Directory folder) => [
  for (final entity
      in folder.listSync()..sort((a, b) => a.path.compareTo(b.path)))
    if (entity is File &&
        RegExp(r'^save\.backup\.\d+\.json$').hasMatch(p.basename(entity.path)))
      entity,
];

GameProgress progressIn(File file) => GameProgress.fromJson(
  jsonDecode(file.readAsStringSync()) as Map<String, Object?>,
);

Future<void> confirmReset(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await tester.tap(inDialog(SettingsScreen.resetConfirmLabel));
  await pumpUntil(tester, () => toastOf(container) != null);
  await tester.pumpAndSettle();
}

Future<void> closeSettings(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await tester.pumpWidget(const SizedBox());
  container.dispose();
}

void main() {
  testWidgets('a reset keeps a backup that Restore brings back', (
    tester,
  ) async {
    final (:container, :folder) = await pumpSettingsOverSave(tester);
    expect(find.text(SettingsScreen.restore), findsNothing);

    await tapAndSettle(tester, find.text(SettingsScreen.resetAction));
    final game = container.read(gameControllerProvider.notifier);
    game.setProgress(withCorrect(progressOf(container), 42));
    expect(
      progressIn(File(p.join(folder.path, 'save.json'))).stats.totalCorrect,
      41,
    );
    await confirmReset(tester, container);

    expect(toastOf(container), SettingsScreen.progressReset);
    expect(progressOf(container).stats, defaultProgress.stats);
    expect(progressOf(container).achievements, defaultProgress.achievements);
    final backups = backupFiles(folder);
    expect(backups, hasLength(1));
    final kept = progressIn(backups.single);
    expect(kept.stats.totalCorrect, 42);
    expect(kept.achievements[recordId]?.unlocked, isTrue);
    await pumpUntil(
      tester,
      () => find.text(SettingsScreen.restore).evaluate().length == 1,
    );

    await tapAndSettle(tester, find.text(SettingsScreen.restore));
    await tester.tap(inDialog(SettingsScreen.restore));
    await pumpUntil(
      tester,
      () => toastOf(container) == SettingsScreen.restored,
    );
    await tester.pumpAndSettle();

    expect(progressOf(container).stats.totalCorrect, 42);
    expect(progressOf(container).achievements[recordId]?.unlocked, isTrue);
    await closeSettings(tester, container);
  });

  testWidgets('a reset that cannot keep a backup changes nothing', (
    tester,
  ) async {
    final (:container, :folder) = await pumpSettingsOverSave(tester);
    final locked = Process.runSync('chmod', ['555', folder.path]);
    expect(locked.exitCode, 0);

    await tapAndSettle(tester, find.text(SettingsScreen.resetAction));
    await confirmReset(tester, container);

    expect(
      toastOf(container),
      startsWith('Could not reset progress: File error: '),
    );
    expect(progressOf(container).stats.totalCorrect, 41);
    expect(progressOf(container).achievements[recordId]?.unlocked, isTrue);
    expect(backupFiles(folder), isEmpty);
    await closeSettings(tester, container);
  });
}
