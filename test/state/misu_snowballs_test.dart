import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/engine/misu_lines.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/domain/models/game_types.dart';
import 'package:swiftie_quiz/domain/models/lyrics.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/domain/models/track.dart';
import 'package:swiftie_quiz/state/edition_provider.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/misu_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';

final DateTime _december = DateTime(2026, 12, 23, 19);

const Duration _beat = Duration(milliseconds: 520);
const Duration _justBefore = Duration(milliseconds: 1);
const Duration _resumeWithin = Duration(milliseconds: 1100);

const Album _midnights = Album(id: 20, title: 'Midnights', coverMedium: null);

Track _track(int id) => Track(
  id: id,
  title: 'Song $id',
  titleShort: 'Song $id',
  duration: 200,
  preview: 'https://cdnt-preview.dzcdn.net/api/1/1/$id.mp3',
  artist: const Artist(id: 12246, name: 'Taylor Swift'),
  album: _midnights,
);

TrackWithLyrics _withLyrics(int id) => TrackWithLyrics(
  track: _track(id),
  lyrics: TrackLyrics(
    lrclibId: id,
    lines: const ['Line one', 'Line two', 'Line three', 'Line four'],
    lineCount: 4,
    sourceTrack: 'Song $id',
    sourceAlbum: 'Midnights',
  ),
);

ProviderContainer _container(
  FakeAsync async, {
  Edition edition = Edition.open,
  MisuVisits visits = MisuVisits.often,
  GameProgress? progress,
}) {
  final container = ProviderContainer.test(
    overrides: [
      clockProvider.overrideWithValue(() => _december.add(async.elapsed)),
      editionProvider.overrideWithValue(edition),
      randomProvider.overrideWithValue(Random(5)),
    ],
  );
  final game = container.read(gameControllerProvider.notifier);
  final start = progress ?? defaultProgress;
  game
    ..setProgress(
      start.copyWith(settings: start.settings.copyWith(seasonalEffects: true)),
    )
    ..setMisuVisits(visits)
    ..setNickname('Sam');
  container.read(misuControllerProvider);
  return container;
}

List<String> _lines(MisuLine kind, Edition edition) => misuLines(
  kind,
  edition: edition,
  name: displayName(edition, 'Sam'),
  now: _december,
  count: 5,
);

Matcher _visitOf(
  MisuLine kind,
  MisuSide side, {
  Edition edition = Edition.open,
  bool long = false,
}) => isA<MisuVisit>()
    .having((visit) => visit.text, 'text', isIn(_lines(kind, edition)))
    .having((visit) => visit.side, 'side', side)
    .having((visit) => visit.long, 'long', long);

MisuVisit? _visit(ProviderContainer container) =>
    container.read(misuControllerProvider).visit;

int _thrown(ProviderContainer container) =>
    container.read(misuControllerProvider).thrown;

List<String> _hints(ProviderContainer container) =>
    container.read(gameControllerProvider).progress.settings.seasonalHints;

MisuController _misu(ProviderContainer container) =>
    container.read(misuControllerProvider.notifier);

GameController _game(ProviderContainer container) =>
    container.read(gameControllerProvider.notifier);

void _greetAndWait(FakeAsync async, ProviderContainer container) {
  _misu(container).greet(_december);
  async.elapse(MisuController.visitDuration);
}

void main() {
  group('misu and snowballs', () {
    test('Misu explains snowballs once', () {
      for (final edition in Edition.values) {
        fakeAsync((async) {
          final first = _container(async, edition: edition);
          _greetAndWait(async, first);
          expect(_visit(first), isNull, reason: '$edition');

          _misu(first).snowballHint();
          expect(
            _visit(first),
            _visitOf(
              MisuLine.snowHint,
              MisuSide.right,
              edition: edition,
              long: true,
            ),
            reason: '$edition',
          );
          expect(_hints(first), ['winter'], reason: '$edition');

          async.elapse(MisuController.longVisitDuration);
          expect(_visit(first), isNull, reason: '$edition');
          _misu(first).snowballHint();
          async.elapse(const Duration(seconds: 30));
          expect(_visit(first), isNull, reason: '$edition second time');

          final saved = GameProgress.fromJson(
            _game(first).state.progress.toJson(),
          );
          first.dispose();

          final second = _container(async, edition: edition, progress: saved);
          _greetAndWait(async, second);
          _misu(second).snowballHint();
          async.elapse(const Duration(seconds: 30));
          expect(_visit(second), isNull, reason: '$edition after a restart');
          expect(_hints(second), ['winter'], reason: '$edition');
          second.dispose();
        });
      }
    });

    test('Misu waits his turn and keeps quiet when his visits are off', () {
      fakeAsync((async) {
        final waiting = _container(async);
        _misu(waiting)
          ..greet(_december)
          ..snowballHint();
        expect(_visit(waiting), _visitOf(MisuLine.greet, MisuSide.right));
        expect(_hints(waiting), isEmpty);
        async.elapse(MisuController.visitDuration - _justBefore);
        expect(_visit(waiting), _visitOf(MisuLine.greet, MisuSide.right));
        async.elapse(_justBefore);
        expect(_visit(waiting), isNull);
        expect(_hints(waiting), isEmpty);
        async.elapse(MisuController.snowballBeat);
        expect(
          _visit(waiting),
          _visitOf(MisuLine.snowHint, MisuSide.right, long: true),
        );
        expect(_hints(waiting), ['winter']);

        final off = _container(async, visits: MisuVisits.off);
        _misu(off)
          ..greet(_december)
          ..snowballHint();
        async.elapse(const Duration(seconds: 30));
        expect(_visit(off), isNull);
        expect(_hints(off), isEmpty);

        final switchedOff = _container(async);
        _misu(switchedOff)
          ..greet(_december)
          ..snowballHint();
        _game(switchedOff).setSeasonalEffects(false);
        expect(_visit(switchedOff), _visitOf(MisuLine.greet, MisuSide.right));
        async.elapse(MisuController.visitDuration);
        expect(_visit(switchedOff), isNull);
        _game(switchedOff).setSeasonalEffects(true);
        async.elapse(const Duration(seconds: 30));
        expect(_visit(switchedOff), isNull);
        expect(_hints(switchedOff), isEmpty);

        final hintShowing = _container(async);
        _greetAndWait(async, hintShowing);
        _misu(hintShowing).snowballHint();
        expect(_visit(hintShowing), isNotNull);
        _game(hintShowing).setSeasonalEffects(false);
        expect(_visit(hintShowing), isNull);
      });
    });

    test('a hit makes Misu duck, answer and throw back', () {
      fakeAsync((async) {
        final container = _container(async);
        _misu(container)
          ..greet(_december)
          ..snowballHit();
        expect(_visit(container), isNull);
        expect(_thrown(container), 0);

        async.elapse(_beat - _justBefore);
        expect(_visit(container), isNull);
        async.elapse(_justBefore);
        expect(_visit(container), _visitOf(MisuLine.snowHit, MisuSide.right));
        expect(_thrown(container), 0);

        async.elapse(_beat - _justBefore);
        expect(_thrown(container), 0);
        async.elapse(_justBefore);
        expect(_thrown(container), 1);

        async.elapse(const Duration(seconds: 5));
        expect(_thrown(container), 1);
      });
    });

    test('Misu holds his throw until the question is answered', () {
      fakeAsync((async) {
        void holdsThenResumes(
          ProviderContainer container, {
          required void Function() release,
          required String reason,
          void Function()? hold,
          Matcher? visitAfter,
        }) {
          expect(_visit(container), isNotNull, reason: reason);
          _misu(container).snowballHit();
          hold?.call();
          async.elapse(const Duration(seconds: 10));
          expect(_visit(container), isNull, reason: reason);
          expect(_thrown(container), 0, reason: reason);

          release();
          async.elapse(_resumeWithin);
          expect(
            _visit(container),
            visitAfter ?? _visitOf(MisuLine.snowHit, MisuSide.left),
            reason: reason,
          );
          expect(_thrown(container), 1, reason: reason);
        }

        final song = _container(async);
        final songGame = _game(song)..startQuickRound();
        songGame.startRound(_track(1), [_track(1)], [_track(1), _track(2)]);
        songGame.answerCorrect(_track(1));
        _misu(song)
            .afterAnswer(correct: true, streak: 5, missRun: 0, roundNumber: 1);
        songGame.startRound(_track(2), [_track(2)], [_track(2), _track(3)]);
        expect(songGame.state.questionOpen, isTrue);
        holdsThenResumes(
          song,
          release: () => songGame.answerCorrect(_track(2)),
          reason: 'song round',
        );

        final lyrics = _container(async);
        final lyricsGame = _game(lyrics)
          ..beginSetup(GameMode.random)
          ..setQuizType(QuizType.lyrics)
          ..setLyricsMode(LyricsMode.nameThatSong)
          ..setLyricsPool([_withLyrics(1), _withLyrics(2)])
          ..setPhase(GamePhase.playing);
        lyricsGame.nextLyricsTrack();
        expect(lyricsGame.state.questionOpen, isTrue);
        _misu(lyrics).afterQuickRound(6);
        holdsThenResumes(
          lyrics,
          release: () {
            lyricsGame.answerCorrect(_track(1));
            _misu(
              lyrics,
            ).afterAnswer(correct: true, streak: 5, missRun: 0, roundNumber: 1);
          },
          reason: 'lyrics round, the answer bringing a visit',
          visitAfter: _visitOf(MisuLine.streak5, MisuSide.left),
        );

        final dialog = _container(async);
        _misu(dialog).afterQuickRound(6);
        holdsThenResumes(
          dialog,
          hold: () => _misu(dialog).cover(covered: true),
          release: () => _misu(dialog).cover(covered: false),
          reason: 'covering dialog',
          visitAfter: _visitOf(MisuLine.snowHit, MisuSide.right),
        );

        final together = _container(async);
        _misu(together).afterQuickRound(6);
        holdsThenResumes(
          together,
          hold: () => _misu(together).togetherGame(running: true),
          release: () => _misu(together).togetherGame(running: false),
          reason: 'play together game',
          visitAfter: _visitOf(MisuLine.snowHit, MisuSide.right),
        );
      });
    });

    test('a hit snow-Misu brings Misu up to complain', () {
      fakeAsync((async) {
        final container = _container(async);
        final misu = _misu(container)..snowMisuHit();
        final complaint = _visit(container);
        expect(complaint, _visitOf(MisuLine.snowCat, MisuSide.right));

        misu.snowMisuHit();
        expect(_visit(container), complaint);

        misu.dismiss();
        final game = _game(container)..startQuickRound();
        game.startRound(_track(1), [_track(1)], [_track(1), _track(2)]);
        misu.snowMisuHit();
        expect(_visit(container), isNull);

        final off = _container(async, visits: MisuVisits.off);
        _misu(off).snowMisuHit();
        expect(_visit(off), isNull);

        async.elapse(const Duration(seconds: 5));
        expect(_thrown(container), 0);
        expect(_thrown(off), 0);
      });
    });
  });
}
