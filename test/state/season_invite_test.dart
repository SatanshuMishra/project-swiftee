import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/models/game_types.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/persistence_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/season_invite_controller.dart';

final DateTime _christmasEve2026 = DateTime(2026, 12, 24, 18);
final DateTime _midJanuary2027 = DateTime(2027, 1, 20, 18);
final DateTime _earlyDecember2027 = DateTime(2027, 12, 10, 18);
final DateTime _earlyDecember2028 = DateTime(2028, 12, 10, 18);
final DateTime _midsummer2027 = DateTime(2027, 7, 1, 18);

final class _SuppliedStatus extends PersistenceController {
  _SuppliedStatus(this._status);

  final PersistenceStatus _status;

  @override
  PersistenceStatus build() => _status;
}

typedef _Row = ({
  String label,
  DateTime now,
  bool effectsOn,
  List<String> answers,
  GamePhase phase,
  PersistenceStatus status,
  bool due,
});

_Row _row(
  String label, {
  DateTime? now,
  bool effectsOn = false,
  List<String> answers = const [],
  GamePhase phase = GamePhase.menu,
  PersistenceStatus status = PersistenceStatus.loaded,
  required bool due,
}) => (
  label: label,
  now: now ?? _christmasEve2026,
  effectsOn: effectsOn,
  answers: answers,
  phase: phase,
  status: status,
  due: due,
);

ProviderContainer _container(_Row row) {
  final container = ProviderContainer.test(
    overrides: [
      clockProvider.overrideWithValue(() => row.now),
      persistenceControllerProvider.overrideWith(
        () => _SuppliedStatus(row.status),
      ),
    ],
  );
  container.read(gameControllerProvider.notifier)
    ..setProgress(
      defaultProgress.copyWith(
        settings: defaultProgress.settings.copyWith(
          seasonalEffects: row.effectsOn,
          seasonalAnswers: row.answers,
        ),
      ),
    )
    ..setPhase(row.phase);
  return container;
}

GameSettings _settings(ProviderContainer container) =>
    container.read(gameControllerProvider).progress.settings;

void main() {
  test(
    'the invitation is due only to players who have not answered this winter',
    () {
      final rows = [
        _row('a', due: true),
        _row('b', phase: GamePhase.roundSummary, due: true),
        _row('c', phase: GamePhase.playing, due: false),
        _row('d', phase: GamePhase.settings, due: false),
        _row('e', effectsOn: true, due: false),
        _row('f', answers: ['winter'], due: false),
        _row('g', answers: ['winter-2026'], due: false),
        _row('h', now: _midJanuary2027, answers: ['winter-2026'], due: false),
        _row('i', now: _earlyDecember2027, answers: ['winter-2026'], due: true),
        _row(
          'j',
          now: _earlyDecember2027,
          answers: ['winter-2026', 'winter-2027'],
          due: false,
        ),
        _row(
          'k',
          now: _earlyDecember2028,
          answers: ['winter-2026', 'winter-2027'],
          due: false,
        ),
        _row('l', now: _midsummer2027, due: false),
        _row('m', status: PersistenceStatus.idle, due: false),
      ];
      for (final row in rows) {
        final container = _container(row);
        expect(
          container.read(seasonInviteProvider),
          row.due,
          reason: 'row ${row.label}',
        );
        container.dispose();
      }

      final closed = _container(_row('a', due: true));
      expect(closed.read(seasonInviteProvider), isTrue);
      closed.read(seasonInviteProvider.notifier).close();
      expect(_settings(closed).seasonalAnswers, ['winter-2026']);
      expect(_settings(closed).seasonalEffects, isFalse);
      expect(closed.read(seasonInviteProvider), isFalse);

      final accepted = _container(_row('a', due: true));
      expect(accepted.read(seasonInviteProvider), isTrue);
      accepted.read(seasonInviteProvider.notifier).accept();
      expect(_settings(accepted).seasonalEffects, isTrue);
      expect(_settings(accepted).seasonalAnswers, ['winter']);
      expect(accepted.read(seasonInviteProvider), isFalse);

      final switched = _container(_row('a', due: true));
      expect(switched.read(seasonInviteProvider), isTrue);
      switched.read(gameControllerProvider.notifier)
        ..setSeasonalEffects(true)
        ..setSeasonalEffects(false);
      expect(_settings(switched).seasonalEffects, isFalse);
      expect(_settings(switched).seasonalAnswers, ['winter']);
      expect(switched.read(seasonInviteProvider), isFalse);
    },
  );
}
