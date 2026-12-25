import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/models/edition.dart';
import 'package:swiftie_quiz/domain/models/game_types.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/state/edition_provider.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/misu_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/ui/cat/cat_icon.dart';
import 'package:swiftie_quiz/ui/kit/whole_word_text.dart';
import 'package:swiftie_quiz/ui/misu/misu_host.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

const String _hint =
    'Hold to roll a snowball. Drop it to build, flick it to throw. '
    'Not at me, Ana.';
const Duration _frame = Duration(milliseconds: 50);
final DateTime _now = DateTime(2026, 12, 24, 12);

Future<void> _wait(WidgetTester tester, Duration length) async {
  for (var spent = Duration.zero; spent < length; spent += _frame) {
    await tester.pump(_frame);
  }
}

void main() {
  testWidgets(
    'a hint asked for during the greeting shows with Misu once it is over',
    (tester) => _hintWaitsForTheGreeting(tester, askedFirst: false),
  );

  testWidgets(
    'a hint asked for before the greeting shows with Misu once it is over',
    (tester) => _hintWaitsForTheGreeting(tester, askedFirst: true),
  );
}

Future<void> _hintWaitsForTheGreeting(
  WidgetTester tester, {
  required bool askedFirst,
}) async {
  tester.view.physicalSize = const Size(1200, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer.test(
    overrides: [
      clockProvider.overrideWithValue(() => _now),
      editionProvider.overrideWithValue(Edition.ana),
      randomProvider.overrideWithValue(Random(7)),
    ],
  );
  container.read(gameControllerProvider.notifier)
    ..setSeasonalEffects(true)
    ..setMisuVisits(MisuVisits.often)
    ..setPhase(GamePhase.menu);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.dark,
        themeAnimationDuration: Duration.zero,
        home: const Material(
          child: Stack(fit: StackFit.expand, children: [MisuHost()]),
        ),
      ),
    ),
  );

  final misu = container.read(misuControllerProvider.notifier);
  if (askedFirst) {
    misu
      ..snowballHint()
      ..greet(_now);
  } else {
    misu
      ..greet(_now)
      ..snowballHint();
  }
  await _wait(tester, const Duration(seconds: 1));
  final line = find.byWidgetPredicate(
    (widget) => widget is WholeWordText && widget.data == _hint,
  );
  expect(line, findsNothing);
  expect(
    container.read(gameControllerProvider).progress.settings.seasonalHints,
    isEmpty,
  );

  await _wait(tester, MisuController.visitDuration);
  await _wait(tester, const Duration(seconds: 3));

  expect(line, findsOneWidget);
  expect(
    tester
        .widget<Opacity>(
          find.ancestor(of: line, matching: find.byType(Opacity)).first,
        )
        .opacity,
    1,
  );
  expect(
    tester
        .widget<FractionalTranslation>(
          find
              .ancestor(
                of: find.byType(CatIcon),
                matching: find.byType(FractionalTranslation),
              )
              .first,
        )
        .translation
        .dy,
    0,
  );
  expect(
    container.read(gameControllerProvider).progress.settings.seasonalHints,
    ['winter'],
  );

  await tester.pumpWidget(const SizedBox());
  container.dispose();
}
