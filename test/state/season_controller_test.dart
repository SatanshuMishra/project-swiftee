import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/season.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/state/attention_controller.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/persistence_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/season_controller.dart';

final DateTime _tenthOfDecemberNoon = DateTime(2026, 12, 10, 12);
final DateTime _lastHourOfNovember = DateTime(2026, 11, 30, 23);
final DateTime _secondOfDecember = DateTime(2026, 12, 2, 9);

const Season _winter = Season(event: SeasonalEvent.winter, strength: 1);

final class _SuppliedStatus extends PersistenceController {
  _SuppliedStatus(this._initial);

  final PersistenceStatus _initial;

  @override
  PersistenceStatus build() => _initial;

  void supply(PersistenceStatus status) => state = status;
}

ProviderContainer _container(
  DateTime Function() clock,
  PersistenceStatus status, {
  bool effectsOn = true,
}) {
  final container = ProviderContainer.test(
    overrides: [
      clockProvider.overrideWithValue(clock),
      persistenceControllerProvider.overrideWith(() => _SuppliedStatus(status)),
    ],
  );
  container
      .read(gameControllerProvider.notifier)
      .setProgress(
        defaultProgress.copyWith(
          settings: defaultProgress.settings.copyWith(
            seasonalEffects: effectsOn,
          ),
        ),
      );
  return container;
}

_SuppliedStatus _persistence(ProviderContainer container) =>
    container.read(persistenceControllerProvider.notifier) as _SuppliedStatus;

void main() {
  test('the season follows the switch', () {
    final container = _container(
      () => _tenthOfDecemberNoon,
      PersistenceStatus.loaded,
    );
    final game = container.read(gameControllerProvider.notifier);

    expect(container.read(seasonProvider), _winter);

    game.setSeasonalEffects(false);
    expect(container.read(seasonProvider), isNull);

    game.setSeasonalEffects(true);
    expect(container.read(seasonProvider), _winter);
  });

  test('nothing seasonal shows before the save is read', () {
    final container = _container(
      () => _tenthOfDecemberNoon,
      PersistenceStatus.idle,
    );

    expect(container.read(seasonProvider), isNull);

    _persistence(container).supply(PersistenceStatus.loading);
    expect(container.read(seasonProvider), isNull);

    _persistence(container).supply(PersistenceStatus.loaded);
    expect(container.read(seasonProvider), _winter);

    final failedContainer = _container(
      () => _tenthOfDecemberNoon,
      PersistenceStatus.failed,
    );

    expect(failedContainer.read(seasonProvider), _winter);
  });

  test('winter starts at midnight while the app is open', () {
    fakeAsync((async) {
      final container = _container(
        () => _lastHourOfNovember.add(async.elapsed),
        PersistenceStatus.loaded,
      );
      final seen = <Season?>[];
      container.listen(
        seasonProvider,
        (_, season) => seen.add(season),
        fireImmediately: true,
      );

      expect(seen, [null]);

      async.elapse(const Duration(hours: 2));
      expect(seen, [null, _winter]);
      expect(async.pendingTimers, hasLength(1));

      container.dispose();
      expect(async.pendingTimers, isEmpty);

      var now = _lastHourOfNovember;
      final sleptContainer = _container(() => now, PersistenceStatus.loaded);
      final attention = sleptContainer.read(attentionProvider.notifier);

      expect(sleptContainer.read(seasonProvider), isNull);

      now = _secondOfDecember;
      attention.focus(focused: false);
      attention.focus(focused: true);

      expect(sleptContainer.read(seasonProvider), _winter);
    });
  });

  test('the calendar season shows with the switch off', () {
    final container = _container(
      () => _tenthOfDecemberNoon,
      PersistenceStatus.idle,
      effectsOn: false,
    );

    expect(container.read(calendarSeasonProvider), isNull);

    _persistence(container).supply(PersistenceStatus.loaded);
    expect(container.read(calendarSeasonProvider), _winter);
    expect(container.read(seasonProvider), isNull);

    container.read(gameControllerProvider.notifier).setSeasonalEffects(true);
    expect(container.read(calendarSeasonProvider), _winter);
    expect(container.read(seasonProvider), _winter);

    final summer = _container(
      () => DateTime(2027, 7, 1, 12),
      PersistenceStatus.loaded,
      effectsOn: false,
    );
    expect(summer.read(calendarSeasonProvider), isNull);
  });

  test('the calendar season starts at midnight with one timer', () {
    fakeAsync((async) {
      final container = _container(
        () => _lastHourOfNovember.add(async.elapsed),
        PersistenceStatus.loaded,
        effectsOn: false,
      );
      final calendar = <Season?>[];
      final shown = <Season?>[];
      container
        ..listen(
          calendarSeasonProvider,
          (_, season) => calendar.add(season),
          fireImmediately: true,
        )
        ..listen(
          seasonProvider,
          (_, season) => shown.add(season),
          fireImmediately: true,
        );

      async.elapse(const Duration(hours: 2));
      expect(calendar, [null, _winter]);
      expect(shown, [null]);
      expect(async.pendingTimers, hasLength(1));

      container.read(gameControllerProvider.notifier).setSeasonalEffects(true);
      expect(container.read(seasonProvider), _winter);
      async.elapse(Duration.zero);
      expect(shown, [null, _winter]);
      expect(async.pendingTimers, hasLength(1));

      container.dispose();
      expect(async.pendingTimers, isEmpty);
    });
  });
}
