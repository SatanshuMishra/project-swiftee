import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:together_protocol/together_protocol.dart';

import '../../../state/together/fake_relay.dart';
import 'join_room_screen_test.dart' show joins, pumpJoin, typed;

const String _refusedLine =
    "Couldn't reach that room. Check the code and your connection.";

List<String> sentCodes(FakeRelay relay) => [
  for (final join in joins(relay)) join.code,
];

Future<void> type(WidgetTester tester, String text) async {
  tester.testTextInput.enterText(text);
  await tester.pump();
}

Future<void> pressEnter(WidgetTester tester) async {
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

void expectBackInField(WidgetTester tester, String code) {
  expect(tester.testTextInput.hasAnyClients, isTrue, reason: code);
  expect(typed(tester), code);
  expect(tester.testTextInput.editingState?['text'], code);
}

void main() {
  testWidgets('after a refused code Enter tries again and typing edits it', (
    tester,
  ) async {
    final relay = FakeRelay();
    await pumpJoin(tester, relay);

    Future<void> refuse(String code) async {
      expect(find.text('Joining…'), findsOneWidget, reason: code);
      relay.push(const RelayError(RelayErrorReason.notFound));
      await tester.pumpAndSettle();
      expect(find.text(_refusedLine), findsOneWidget, reason: code);
      expectBackInField(tester, code);
    }

    await type(tester, 'abcd');
    await pressEnter(tester);
    await refuse('ABCD');

    await pressEnter(tester);
    await refuse('ABCD');

    await type(tester, 'wxyz');
    expect(typed(tester), 'WXYZ');
    await pressEnter(tester);
    await refuse('WXYZ');

    await tester.tap(find.text('Join →'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await refuse('WXYZ');

    await pressEnter(tester);
    expect(find.text('Joining…'), findsOneWidget);
    expect(sentCodes(relay), ['ABCD', 'ABCD', 'WXYZ', 'WXYZ', 'WXYZ']);
  });

  testWidgets('a code that is too short can be finished and sent at once', (
    tester,
  ) async {
    final relay = FakeRelay();
    await pumpJoin(tester, relay);

    await type(tester, 'ab');
    await pressEnter(tester);
    await tester.pumpAndSettle();

    expect(find.text('Room codes are 4 letters.'), findsOneWidget);
    expect(relay.connections, 0);
    expect(sentCodes(relay), isEmpty);
    expectBackInField(tester, 'AB');

    await type(tester, 'abcd');
    await pressEnter(tester);

    expect(find.text('Joining…'), findsOneWidget);
    expect(sentCodes(relay), ['ABCD']);
  });
}
