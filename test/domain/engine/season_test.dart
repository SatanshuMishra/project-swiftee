import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/season.dart';

void main() {
  test('winter is full from 1 December to 14 February', () {
    final days = [
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 31, 12),
      DateTime(2027, 1, 1, 12),
      DateTime(2027, 2, 14, 23, 59),
    ];

    for (final day in days) {
      final season = seasonOf(day);
      expect(season, isNotNull, reason: '$day');
      expect(season!.event, SeasonalEvent.winter, reason: '$day');
      expect(season.strength, 1, reason: '$day');
      expect(season.melting, isFalse, reason: '$day');
    }
  });

  test('winter melts from 15 February and is gone on 1 March', () {
    for (final (year, lastDay) in [(2027, 28), (2028, 29)]) {
      var dayBefore = seasonOf(DateTime(year, 2, 14, 12))!.strength;
      for (var day = 15; day <= lastDay; day++) {
        final date = DateTime(year, 2, day, 12);
        final season = seasonOf(date);
        expect(season, isNotNull, reason: '$date');
        expect(season!.event, SeasonalEvent.winter, reason: '$date');
        expect(season.melting, isTrue, reason: '$date');
        expect(season.strength, greaterThan(0), reason: '$date');
        expect(season.strength, lessThan(1), reason: '$date');
        expect(season.strength, lessThan(dayBefore), reason: '$date');
        dayBefore = season.strength;
      }
    }

    final seasonless = [
      DateTime(2027, 3, 1),
      DateTime(2028, 3, 1),
      DateTime(2027, 7, 1, 12),
      DateTime(2027, 11, 30, 23, 59),
    ];
    for (final day in seasonless) {
      expect(seasonOf(day), isNull, reason: '$day');
    }
  });
}
