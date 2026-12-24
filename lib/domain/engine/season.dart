enum SeasonalEvent { winter }

final class Season {
  const Season({required this.event, required this.strength});

  final SeasonalEvent event;
  final double strength;

  bool get melting => strength < 1;

  @override
  bool operator ==(Object other) =>
      other is Season && other.event == event && other.strength == strength;

  @override
  int get hashCode => Object.hash(event, strength);

  @override
  String toString() =>
      'Season(event: $event, strength: $strength, melting: $melting)';
}

Season? seasonOf(DateTime now) => _winterOn(now.year, now.month, now.day);

String seasonNameOf(SeasonalEvent event) => switch (event) {
  SeasonalEvent.winter => 'winter',
};

String? seasonKeyOf(DateTime now) => switch (seasonOf(now)) {
  null => null,
  Season(:final event) => '${seasonNameOf(event)}-${_seasonYear(event, now)}',
};

bool seasonalInviteDue({
  required DateTime now,
  required bool effectsOn,
  required List<String> answers,
}) {
  final season = seasonOf(now);
  final key = seasonKeyOf(now);
  if (season == null || key == null || effectsOn) {
    return false;
  }
  final name = seasonNameOf(season.event);
  final earlierKeys = {
    for (final answer in answers)
      if (answer.startsWith('$name-') && answer != key) answer,
  };
  return !answers.contains(name) &&
      !answers.contains(key) &&
      earlierKeys.length < _closedSeasonsBeforeSilence;
}

const int _closedSeasonsBeforeSilence = 2;

int _seasonYear(SeasonalEvent event, DateTime now) => switch (event) {
  SeasonalEvent.winter =>
    now.month == DateTime.december ? now.year : now.year - 1,
};

const int _firstMeltDay = 15;

const Season _fullWinter = Season(event: SeasonalEvent.winter, strength: 1);

Season? _winterOn(int year, int month, int day) => switch (month) {
  DateTime.december || DateTime.january => _fullWinter,
  DateTime.february when day < _firstMeltDay => _fullWinter,
  DateTime.february => Season(
    event: SeasonalEvent.winter,
    strength: _meltStrength(year, day),
  ),
  _ => null,
};

double _meltStrength(int year, int day) {
  final lastDayOfFebruary = DateTime.utc(year, DateTime.march, 0).day;
  final meltDays = lastDayOfFebruary - _firstMeltDay + 1;
  final daysMelted = day - _firstMeltDay + 1;
  return 1 - daysMelted / (meltDays + 1);
}
