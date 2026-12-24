import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/domain/models/game_types.dart';
import 'package:swiftie_quiz/domain/models/progress.dart';
import 'package:swiftie_quiz/state/game_controller.dart';
import 'package:swiftie_quiz/state/persistence_controller.dart';
import 'package:swiftie_quiz/state/providers.dart';
import 'package:swiftie_quiz/state/toast_controller.dart';
import 'package:swiftie_quiz/ui/overlays/season_invite.dart';
import 'package:swiftie_quiz/ui/overlays/toast_host.dart';
import 'package:swiftie_quiz/ui/theme/app_motion.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';

import '../large_text.dart';

const Size _window = Size(1024, 800);
final DateTime _christmasEve2026 = DateTime(2026, 12, 24, 18);

final class _SaveRead extends PersistenceController {
  @override
  PersistenceStatus build() => PersistenceStatus.loaded;
}

ProviderContainer _menuOnChristmasEve() {
  final container = ProviderContainer.test(
    overrides: [
      clockProvider.overrideWithValue(() => _christmasEve2026),
      persistenceControllerProvider.overrideWith(_SaveRead.new),
    ],
  );
  container.read(gameControllerProvider.notifier)
    ..setProgress(
      defaultProgress.copyWith(
        settings: defaultProgress.settings.copyWith(
          seasonalEffects: false,
          seasonalAnswers: const [],
        ),
      ),
    )
    ..setPhase(GamePhase.menu);
  return container;
}

Future<void> _pumpBeside(
  WidgetTester tester,
  ProviderContainer container, {
  bool reducedMotion = false,
}) => tester.pumpWidget(
  UncontrolledProviderScope(
    container: container,
    child: MaterialApp(
      theme: AppTheme.dark,
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
        child: app!,
      ),
      home: const Stack(children: [SeasonInvite(), ToastHost()]),
    ),
  ),
);

Future<void> _unmount(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump();
  container.dispose();
}

GameSettings _settings(ProviderContainer container) =>
    container.read(gameControllerProvider).progress.settings;

Finder _invitation() => find.ancestor(
  of: find.text(SeasonInvite.title),
  matching: find.byType(ToastCard),
);

Finder _cardOf(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(ToastCard));

void main() {
  setUpAll(loadRealFonts);

  testWidgets('the invitation stays until it is clicked or closed', (
    tester,
  ) async {
    tester.view
      ..physicalSize = _window
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final waited = _menuOnChristmasEve();
    await _pumpBeside(tester, waited);
    await tester.pump();
    await tester.pump(const Duration(seconds: 60));
    expect(find.byType(ToastCard), findsOneWidget);
    expect(
      find.descendant(
        of: _invitation(),
        matching: find.text('Click here to turn on the snow'),
      ),
      findsOneWidget,
    );
    expect(find.text("It's the winter season"), findsOneWidget);
    final shown = tester.getRect(_invitation());
    expect(shown.width, 300);
    expect(shown.top, 16);
    expect(shown.right, _window.width - 16);
    await _unmount(tester, waited);

    final clicked = _menuOnChristmasEve();
    await _pumpBeside(tester, clicked);
    await tester.pump();
    await tester.pump(AppMotion.toastSlide);
    await tester.tap(find.text(SeasonInvite.title));
    await tester.pump();
    expect(_settings(clicked).seasonalEffects, isTrue);
    expect(_invitation(), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ToastCard), findsNothing);
    await _unmount(tester, clicked);

    final closed = _menuOnChristmasEve();
    await _pumpBeside(tester, closed);
    await tester.pump();
    await tester.pump(AppMotion.toastSlide);
    await tester.tap(find.bySemanticsLabel(ToastCloseButton.label));
    await tester.pump();
    expect(_settings(closed).seasonalEffects, isFalse);
    expect(_settings(closed).seasonalAnswers, ['winter-2026']);
    expect(_invitation(), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ToastCard), findsNothing);
    await _unmount(tester, closed);

    final shared = _menuOnChristmasEve();
    await _pumpBeside(tester, shared);
    await tester.pump();
    shared.read(toastControllerProvider.notifier).show('Backup restored');
    await tester.pump();
    await tester.pump(AppMotion.toastSlide);
    expect(find.byType(ToastCard), findsNWidgets(2));
    final invitation = tester.getRect(_invitation());
    final ordinary = tester.getRect(_cardOf('Backup restored'));
    expect(ordinary.right, invitation.right);
    expect(ordinary.width, invitation.width);
    expect(invitation.overlaps(ordinary), isFalse);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.text('Backup restored'), findsNothing);
    expect(_invitation(), findsOneWidget);
    expect(tester.getRect(_invitation()).top, 16);
    await _unmount(tester, shared);

    final still = _menuOnChristmasEve();
    await _pumpBeside(tester, still, reducedMotion: true);
    await tester.pump();
    await tester.tap(find.text(SeasonInvite.title));
    await tester.pump();
    expect(_settings(still).seasonalEffects, isTrue);
    expect(find.byType(ToastCard), findsNothing);
    await _unmount(tester, still);
  });

  testWidgets('the invitation is answered from the keyboard', (tester) async {
    tester.view
      ..physicalSize = _window
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    bool focusedOnClose() {
      final focused = FocusManager.instance.primaryFocus?.context;
      return focused != null &&
          find
              .descendant(
                of: find.byWidget(focused.widget),
                matching: find.byType(ToastCard),
              )
              .evaluate()
              .isEmpty &&
          find
              .ancestor(
                of: find.byWidget(focused.widget),
                matching: find.byType(ToastCloseButton),
              )
              .evaluate()
              .isNotEmpty;
    }

    final accepted = _menuOnChristmasEve();
    await _pumpBeside(tester, accepted);
    await tester.pump();
    await tester.pump(AppMotion.toastSlide);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focusedOnClose(), isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(_settings(accepted).seasonalEffects, isTrue);
    expect(_settings(accepted).seasonalAnswers, ['winter']);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ToastCard), findsNothing);
    await _unmount(tester, accepted);

    final closed = _menuOnChristmasEve();
    await _pumpBeside(tester, closed);
    await tester.pump();
    await tester.pump(AppMotion.toastSlide);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(focusedOnClose(), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(_settings(closed).seasonalEffects, isFalse);
    expect(_settings(closed).seasonalAnswers, ['winter-2026']);
    await _unmount(tester, closed);
  });
}
