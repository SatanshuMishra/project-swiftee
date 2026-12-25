import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swiftie_quiz/domain/engine/season.dart';
import 'package:swiftie_quiz/state/attention_controller.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/persistence_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';

final calendarSeasonProvider =
    NotifierProvider<CalendarSeasonController, Season?>(
      CalendarSeasonController.new,
    );

final seasonProvider = NotifierProvider<SeasonController, Season?>(
  SeasonController.new,
);

class CalendarSeasonController extends Notifier<Season?> {
  Timer? _midnight;

  @override
  Season? build() {
    ref.onDispose(_stopTimer);
    final status = ref.watch(persistenceControllerProvider);
    if (!_saveRead(status)) {
      return null;
    }
    ref.listen(attentionProvider.select((attention) => attention.focused), (
      wasFocused,
      focused,
    ) {
      if (wasFocused == false && focused) {
        _recheck();
      }
    });
    _armMidnight();
    return seasonOf(_now());
  }

  bool _saveRead(PersistenceStatus status) => switch (status) {
    PersistenceStatus.idle || PersistenceStatus.loading => false,
    PersistenceStatus.loaded || PersistenceStatus.failed => true,
  };

  DateTime _now() => ref.read(clockProvider)();

  void _recheck() {
    _armMidnight();
    state = seasonOf(_now());
  }

  void _armMidnight() {
    _stopTimer();
    final now = _now();
    final nextMidnight = DateTime(now.year, now.month, now.day + 1);
    _midnight = Timer(nextMidnight.difference(now), _recheck);
  }

  void _stopTimer() {
    _midnight?.cancel();
    _midnight = null;
  }
}

class SeasonController extends Notifier<Season?> {
  @override
  Season? build() {
    final enabled = ref.watch(
      gameControllerProvider.select(
        (game) => game.progress.settings.seasonalEffects,
      ),
    );
    return enabled ? ref.watch(calendarSeasonProvider) : null;
  }
}
