import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/data/save/migrations.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/state/game_controller.dart';

Map<String, Object?> v6Save() => {
  'version': 6,
  'achievements': {
    'first_meow': {
      'unlocked': true,
      'unlockedAt': '2026-02-15T14:30:00Z',
      'song': 'Tim McGraw',
      'albumId': '12345',
      'trackId': '111',
    },
    'purrfect_streak': {
      'unlocked': false,
      'unlockedAt': null,
      'song': null,
      'albumId': null,
      'trackId': null,
    },
  },
  'stats': {
    'totalCorrect': 42,
    'albumsPlayed': ['12345', '67890'],
    'tracksGuessedPerAlbum': {
      '12345': ['111', '222'],
      '67890': ['333'],
    },
    'totalLyricsCorrect': 9,
    'nameThaSongCorrect': 5,
    'lyricsOrLieCorrect': 4,
  },
  'settings': {
    'theme': 'light',
    'volume': 0.35,
    'mediumTimer': 25,
    'hardTimer': 15,
    'misuVisits': 'often',
    'nickname': 'Sam',
    'togetherLink': 'https://swiftie.satanshu.tech/#key',
    'saveCovers': true,
  },
  'updater': {
    'autoCheckEnabled': false,
    'lastCheckedAt': '2026-10-05T08:00:00.000Z',
    'skippedVersions': ['0.2.3', '0.2.4'],
    'remindLaterUntil': '2026-10-06T08:00:00.000Z',
  },
};

void main() {
  test('a version 6 save loads unchanged with seasonal effects off', () {
    final input = v6Save();

    final result = migrateToLatest(input);

    expect(result.keys, v6Save().keys);
    expect(result['version'], 8);
    for (final key in ['achievements', 'stats', 'updater']) {
      expect(result[key], v6Save()[key], reason: key);
    }
    final settings = result['settings']! as Map<String, Object?>;
    final before = v6Save()['settings']! as Map<String, Object?>;
    expect(settings.keys, [
      ...before.keys,
      'seasonalEffects',
      'seasonalHints',
      'seasonalAnswers',
    ]);
    for (final MapEntry(:key, :value) in before.entries) {
      expect(settings[key], value, reason: key);
    }
    expect(settings['seasonalEffects'], isFalse);
    expect(settings['seasonalHints'], isEmpty);
    expect(settings['seasonalAnswers'], isEmpty);
    expect(input, v6Save());

    final progress = GameProgress.fromJson(result);
    expect(progress.version, 8);
    expect(progress.settings.saveCovers, isTrue);
    expect(progress.settings.seasonalEffects, isFalse);
    expect(progress.settings.seasonalHints, isEmpty);
    expect(progress.settings.seasonalAnswers, isEmpty);
    expect(progress.toJson(), result);
    expect(GameProgress.fromJson(progress.toJson()), progress);
  });

  test(
    'seasonal effects stay off and a hint stays remembered after a restart',
    () {
      final container = ProviderContainer.test();
      container.read(gameControllerProvider.notifier)
        ..setSeasonalEffects(false)
        ..rememberSeasonalHint('winter')
        ..rememberSeasonalHint('winter');

      final saved = container.read(gameControllerProvider).progress.toJson();
      final restored = GameProgress.fromJson(saved);

      expect(restored.settings.seasonalEffects, isFalse);
      expect(restored.settings.seasonalHints, ['winter']);
      expect(restored.settings.seasonalAnswers, ['winter']);
      expect(
        () => restored.settings.seasonalHints.add('spring'),
        throwsUnsupportedError,
      );
    },
  );
}
