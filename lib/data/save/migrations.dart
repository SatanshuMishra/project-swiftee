import 'package:swiftie_quiz/data/save/save_error.dart';

typedef SaveMigration = Map<String, Object?> Function(Map<String, Object?>);

const int currentSaveVersion = 8;

const Map<int, SaveMigration> _migrations = {
  1: _migrateV1ToV2,
  2: _migrateV2ToV3,
  3: _migrateV3ToV4,
  4: _migrateV4ToV5,
  5: _migrateV5ToV6,
  6: _migrateV6ToV7,
  7: _migrateV7ToV8,
};

int? declaredSaveVersion(Map<String, Object?> state) =>
    switch (state['version']) {
      final int version when version >= 0 => version,
      _ => null,
    };

Map<String, Object?> migrateToLatest(Map<String, Object?> state) =>
    _migrateFrom(declaredSaveVersion(state) ?? 1, state);

Map<String, Object?> _migrateFrom(int version, Map<String, Object?> state) {
  if (version >= currentSaveVersion) {
    return state;
  }
  final step = _migrations[version];
  if (step == null) {
    throw MissingMigrationError(version);
  }
  return _migrateFrom(version + 1, step(state));
}

Map<String, Object?> _migrateV1ToV2(Map<String, Object?> state) {
  final stats = switch (state['stats']) {
    final Map<String, Object?> object => object,
    _ => throw const SaveParseError('stats missing or not an object'),
  };
  return {
    ...state,
    'stats': {
      ...stats,
      for (final counter in const [
        'totalLyricsCorrect',
        'nameThaSongCorrect',
        'lyricsOrLieCorrect',
      ])
        if (!stats.containsKey(counter)) counter: 0,
    },
    'version': 2,
  };
}

Map<String, Object?> _migrateV2ToV3(Map<String, Object?> state) => {
  ...state,
  if (!state.containsKey('updater'))
    'updater': {
      'autoCheckEnabled': true,
      'lastCheckedAt': null,
      'skippedVersions': <Object?>[],
      'remindLaterUntil': null,
    },
  'version': 3,
};

Map<String, Object?> _migrateV3ToV4(Map<String, Object?> state) => {
  ...state,
  if (state['achievements'] case final Map<String, Object?> achievements)
    'achievements': {
      for (final MapEntry(:key, :value) in achievements.entries)
        key: switch (value) {
          final Map<String, Object?> record => {
            ...record,
            for (final field in const ['song', 'albumId', 'trackId'])
              if (!record.containsKey(field)) field: null,
          },
          _ => value,
        },
    },
  if (state['settings'] case final Map<String, Object?> settings)
    'settings': {
      ...settings,
      if (!settings.containsKey('misuVisits')) 'misuVisits': 'sometimes',
      if (!settings.containsKey('nickname')) 'nickname': null,
    },
  'version': 4,
};

Map<String, Object?> _migrateV4ToV5(Map<String, Object?> state) => {
  ...state,
  if (state['settings'] case final Map<String, Object?> settings)
    'settings': {
      ...settings,
      if (!settings.containsKey('togetherLink')) 'togetherLink': null,
    },
  'version': 5,
};

Map<String, Object?> _migrateV5ToV6(Map<String, Object?> state) => {
  ...state,
  if (state['settings'] case final Map<String, Object?> settings)
    'settings': {
      ...settings,
      if (!settings.containsKey('saveCovers')) 'saveCovers': false,
    },
  'version': 6,
};

Map<String, Object?> _migrateV6ToV7(Map<String, Object?> state) => {
  ...state,
  if (state['settings'] case final Map<String, Object?> settings)
    'settings': {
      ...settings,
      if (!settings.containsKey('seasonalEffects')) 'seasonalEffects': true,
      if (!settings.containsKey('seasonalHints')) 'seasonalHints': <Object?>[],
    },
  'version': 7,
};

Map<String, Object?> _migrateV7ToV8(Map<String, Object?> state) => {
  ...state,
  if (state['settings'] case final Map<String, Object?> settings)
    'settings': {
      ...settings,
      'seasonalEffects': false,
      if (settings['seasonalHints'] case final List<Object?> hints)
        'seasonalHints': [
          for (final hint in hints)
            if (hint != 'winter') hint,
        ],
      'seasonalAnswers': <Object?>[
        if (settings['seasonalEffects'] == false) 'winter',
      ],
    },
  'version': 8,
};
