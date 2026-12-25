import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:swiftie_quiz/ui/kit/pill_button.dart';
import 'package:swiftie_quiz/ui/overlays/toast_host.dart';
import 'package:swiftie_quiz/ui/theme/app_theme.dart';
import 'package:swiftie_quiz/ui/theme/app_tokens.dart';

List<BoxDecoration> _rings(WidgetTester tester) => [
  for (final box in tester.widgetList<DecoratedBox>(
    find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.position == DecorationPosition.foreground &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).border ==
              Border.all(
                color: AppTokens.dark.coral,
                width: Pressable.focusRingWidth,
                strokeAlign:
                    BorderSide.strokeAlignOutside +
                    2 * Pressable.focusRingGap / Pressable.focusRingWidth,
              ),
    ),
  ))
    box.decoration as BoxDecoration,
];

void main() {
  testWidgets('a card that can be clicked rings itself or its close button, '
      'never both', (tester) async {
    var taps = 0;
    var closes = 0;
    Widget card({required bool tappable}) => MaterialApp(
      theme: AppTheme.dark,
      themeAnimationDuration: Duration.zero,
      home: Material(
        child: Center(
          child: SizedBox(
            width: 300,
            child: ToastCard(
              title: "It's the winter season",
              sub: 'Click here to turn on the snow',
              onTap: tappable ? () => taps += 1 : null,
              onDismiss: () => closes += 1,
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(card(tappable: false));
    final plainClose = tester.getRect(find.byType(ToastCloseButton));
    final plainCard = tester.getRect(find.byType(ToastCard));

    await tester.pumpWidget(card(tappable: true));
    expect(tester.getRect(find.byType(ToastCloseButton)), plainClose);
    expect(tester.getRect(find.byType(ToastCard)), plainCard);
    expect(_rings(tester), isEmpty);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_rings(tester).map((ring) => ring.borderRadius), [
      const BorderRadius.all(Radius.circular(ToastCard.radius)),
    ]);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect((taps, closes), (1, 0));

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_rings(tester).map((ring) => ring.borderRadius), [
      ToastCloseButton.radius,
    ]);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect((taps, closes), (1, 1));

    await tester.tap(find.byType(ToastCloseButton));
    expect((taps, closes), (1, 2));
    await tester.tapAt(plainCard.centerLeft + const Offset(20, 0));
    expect((taps, closes), (2, 2));
  });
}
