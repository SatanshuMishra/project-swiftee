import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/data/save/migrations.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';

Map<String, Object?> v7Save({
  required bool seasonalEffects,
  required List<Object?> seasonalHints,
}) => {
  'version': 7,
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
    'seasonalEffects': seasonalEffects,
    'seasonalHints': seasonalHints,
  },
  'updater': {
    'autoCheckEnabled': false,
    'lastCheckedAt': '2026-10-05T08:00:00.000Z',
    'skippedVersions': ['0.2.3', '0.2.4'],
    'remindLaterUntil': '2026-10-06T08:00:00.000Z',
  },
};

Map<String, Object?> v8SaveWithoutSeasonalChoice() {
  final save = v7Save(seasonalEffects: true, seasonalHints: []);
  final settings = {...save['settings']! as Map<String, Object?>}
    ..remove('seasonalEffects')
    ..remove('seasonalAnswers');
  return {...save, 'version': 8, 'settings': settings};
}

void main() {
  test(
    'a version 7 save loads with snow off and remembers who had turned it off',
    () {
      final cases = [
        (
          save: () => v7Save(seasonalEffects: true, seasonalHints: ['winter']),
          answers: <String>[],
        ),
        (
          save: () => v7Save(seasonalEffects: false, seasonalHints: []),
          answers: ['winter'],
        ),
      ];

      for (final (:save, :answers) in cases) {
        final input = save();

        final result = migrateToLatest(input);

        expect(result['version'], 8);
        expect(result.keys, save().keys);
        for (final key in ['achievements', 'stats', 'updater']) {
          expect(result[key], save()[key], reason: key);
        }
        final settings = result['settings']! as Map<String, Object?>;
        final before = save()['settings']! as Map<String, Object?>;
        expect(settings.keys.toSet(), {...before.keys, 'seasonalAnswers'});
        for (final MapEntry(:key, :value) in before.entries) {
          if (key == 'seasonalEffects' || key == 'seasonalHints') {
            continue;
          }
          expect(settings[key], value, reason: key);
        }
        expect(settings['seasonalEffects'], isFalse);
        expect(settings['seasonalHints'], isEmpty);
        expect(settings['seasonalAnswers'], answers);
        expect(input, save());

        final progress = GameProgress.fromJson(result);
        expect(progress.version, 8);
        expect(progress.settings.seasonalEffects, isFalse);
        expect(progress.settings.seasonalHints, isEmpty);
        expect(progress.settings.seasonalAnswers, answers);
        expect(progress.toJson(), result);
        expect(GameProgress.fromJson(progress.toJson()), progress);
      }

      final unanswered = GameProgress.fromJson(
        migrateToLatest(v8SaveWithoutSeasonalChoice()),
      );
      expect(unanswered.version, 8);
      expect(unanswered.settings.seasonalEffects, isFalse);
      expect(unanswered.settings.seasonalAnswers, isEmpty);
      expect(defaultProgress.version, 8);
      expect(defaultProgress.settings.seasonalEffects, isFalse);
      expect(defaultProgress.settings.seasonalAnswers, isEmpty);
    },
  );
}
