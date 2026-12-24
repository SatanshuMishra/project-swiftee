import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/services/window/window_bounds.dart';
import 'package:window_manager/window_manager.dart';

const MethodChannel _windowChannel = MethodChannel('window_manager');

Rect _boundsAnswer(int number) =>
    Rect.fromLTWH(100.0 + 10 * number, 50.0 + number, 800, 600);

Map<String, Object?> _encode(Rect bounds) => {
  'x': bounds.left,
  'y': bounds.top,
  'width': bounds.width,
  'height': bounds.height,
};

Future<void> _sendWindowEvent(String eventName) async {
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  await messenger.handlePlatformMessage(
    _windowChannel.name,
    const StandardMethodCodec().encodeMethodCall(
      MethodCall('onEvent', {'eventName': eventName}),
    ),
    (_) {},
  );
  await pumpEventQueue();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late int boundsQuestions;
  late Future<Object?> Function(int number) answer;

  setUp(() {
    boundsQuestions = 0;
    answer = (number) async => _encode(_boundsAnswer(number));
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, (call) async {
          if (call.method != 'getBounds') return true;
          boundsQuestions += 1;
          return answer(boundsQuestions);
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_windowChannel, null);
  });

  test('a dragged window reports where it is', () async {
    final bounds = windowBounds(windowManager);
    final firstHeard = <Rect>[];
    final first = bounds.listen(firstHeard.add);

    for (final eventName in ['move', 'moved', 'resize', 'resized']) {
      await _sendWindowEvent(eventName);
    }

    expect(firstHeard, [
      _boundsAnswer(1),
      _boundsAnswer(2),
      _boundsAnswer(3),
      _boundsAnswer(4),
    ]);

    await first.cancel();
    await _sendWindowEvent('moved');

    expect(firstHeard, hasLength(4));
    expect(boundsQuestions, 4);

    final secondHeard = <Rect>[];
    final second = bounds.listen(secondHeard.add);
    addTearDown(second.cancel);
    await _sendWindowEvent('move');

    expect(secondHeard, [_boundsAnswer(5)]);
    expect(firstHeard, hasLength(4));
  });

  test('the window is asked for its bounds one question at a time', () async {
    final heldAnswer = Completer<Object?>();
    answer = (number) => number == 1
        ? heldAnswer.future
        : Future.value(_encode(_boundsAnswer(number)));
    final heard = <Rect>[];
    final subscription = windowBounds(windowManager).listen(heard.add);
    addTearDown(subscription.cancel);

    for (var moved = 0; moved < 40; moved += 1) {
      await _sendWindowEvent('moved');
    }

    expect(boundsQuestions, 1);
    expect(heard, isEmpty);

    heldAnswer.complete(_encode(_boundsAnswer(1)));
    await pumpEventQueue();

    expect(boundsQuestions, 2);
    expect(heard.last, _boundsAnswer(2));
  });
}
