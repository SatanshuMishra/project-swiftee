import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/models/backup_entry.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/state/edition_provider.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/persistence_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/updater_controller.dart';
import 'package:swiftie_quiz/ui/screens/settings_screen.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

class LoadedPersistence extends PersistenceController {
  @override
  PersistenceStatus build() => PersistenceStatus.loaded;

  @override
  Future<List<BackupEntry>> listBackups() async => const [];
}

class IdleUpdater extends UpdaterController {
  IdleUpdater(super.ref);

  @override
  Future<void> check({bool manual = false}) async {}
}

Future<ProviderContainer> pumpSettings(
  WidgetTester tester,
  Edition edition,
) async {
  tester.view.physicalSize = const Size(1024, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer.test(
    overrides: [
      editionProvider.overrideWithValue(edition),
      persistenceControllerProvider.overrideWith(LoadedPersistence.new),
      updaterControllerProvider.overrideWith(IdleUpdater.new),
      appVersionProvider.overrideWithValue(const AsyncData('0.5.6')),
    ],
  );
  await tester.pumpWidget(
    UncontrolledProviderScope(
      key: ObjectKey(container),
      container: container,
      child: MaterialApp(theme: AppTheme.dark, home: const SettingsScreen()),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

bool seasonalEffectsOf(ProviderContainer container) =>
    container.read(gameControllerProvider).progress.settings.seasonalEffects;

List<String> seasonalAnswersOf(ProviderContainer container) =>
    container.read(gameControllerProvider).progress.settings.seasonalAnswers;

void main() {
  testWidgets('the seasonal effects switch starts off and turns on and off', (
    tester,
  ) async {
    final title = find.text('Seasonal effects');
    final switchTrack = find.descendant(
      of: find.ancestor(of: title, matching: find.byType(MergeSemantics)),
      matching: find.byType(AnimatedContainer),
    );
    for (final edition in [Edition.open, Edition.ana]) {
      final container = await pumpSettings(tester, edition);

      expect(SettingsScreen.seasonalTitle, 'Seasonal effects');
      expect(
        SettingsScreen.seasonalNote,
        'Festive touches through the year, like snow in winter.',
      );
      expect(title, findsOneWidget);
      expect(
        find.text('Festive touches through the year, like snow in winter.'),
        findsOneWidget,
      );
      expect(seasonalEffectsOf(container), isFalse);
      expect(seasonalAnswersOf(container), isEmpty);
      expect(tester.getSemantics(title), isSemantics(isToggled: false));

      expect(switchTrack, findsOneWidget);
      await tester.ensureVisible(switchTrack);
      await tester.pumpAndSettle();
      await tester.tap(switchTrack);
      await tester.pumpAndSettle();
      expect(seasonalEffectsOf(container), isTrue);
      expect(seasonalAnswersOf(container), ['winter']);
      expect(tester.getSemantics(title), isSemantics(isToggled: true));

      await tester.tap(switchTrack);
      await tester.pumpAndSettle();
      expect(seasonalEffectsOf(container), isFalse);
      expect(seasonalAnswersOf(container), ['winter']);
      expect(tester.getSemantics(title), isSemantics(isToggled: false));
    }
  });
}
