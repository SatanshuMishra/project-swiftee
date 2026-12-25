import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swiftie_quiz/domain/engine/season.dart';
import 'package:swiftie_quiz/domain/models/game_types.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/season_controller.dart';

final seasonInviteProvider = NotifierProvider<SeasonInviteController, bool>(
  SeasonInviteController.new,
);

class SeasonInviteController extends Notifier<bool> {
  @override
  bool build() {
    final season = ref.watch(calendarSeasonProvider);
    final phase = ref.watch(
      gameControllerProvider.select((game) => game.phase),
    );
    final settings = ref.watch(
      gameControllerProvider.select((game) => game.progress.settings),
    );
    return season != null &&
        _invitesOn(phase) &&
        seasonalInviteDue(
          now: _now(),
          effectsOn: settings.seasonalEffects,
          answers: settings.seasonalAnswers,
        );
  }

  void accept() {
    if (!state) {
      return;
    }
    ref.read(gameControllerProvider.notifier).acceptSeasonalInvite();
  }

  void close() {
    final key = seasonKeyOf(_now());
    if (!state || key == null) {
      return;
    }
    ref.read(gameControllerProvider.notifier).declineSeasonalInvite(key);
  }

  DateTime _now() => ref.read(clockProvider)();

  bool _invitesOn(GamePhase phase) => switch (phase) {
    GamePhase.menu || GamePhase.roundSummary => true,
    GamePhase.nickname ||
    GamePhase.albumSelect ||
    GamePhase.setup ||
    GamePhase.lyricsLoading ||
    GamePhase.playing ||
    GamePhase.recordShelf ||
    GamePhase.settings ||
    GamePhase.together => false,
  };
}
