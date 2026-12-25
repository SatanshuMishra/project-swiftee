import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/services/window/system_motion.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> asked;
  late bool answer;

  TestDefaultBinaryMessenger messenger() =>
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  Future<void> macSays(String method, Object? arguments) =>
      messenger().handlePlatformMessage(
        systemMotionChannel.name,
        systemMotionChannel.codec.encodeMethodCall(
          MethodCall(method, arguments),
        ),
        (_) {},
      );

  setUp(() {
    asked = [];
    answer = false;
    messenger().setMockMethodCallHandler(systemMotionChannel, (call) async {
      asked = [...asked, call.method];
      return answer;
    });
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger().setMockMethodCallHandler(systemMotionChannel, null);
  });

  test('a Mac answers whether it asks for less motion', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final motion = MacSystemMotion();

    expect(await motion.reduced(), isFalse);
    answer = true;
    expect(await motion.reduced(), isTrue);
    expect(asked, ['reduced', 'reduced']);
  });

  test('a Mac that cannot answer counts as full motion', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    messenger().setMockMethodCallHandler(systemMotionChannel, null);

    expect(await MacSystemMotion().reduced(), isFalse);
  });

  test('other platforms are never asked', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    answer = true;

    expect(await MacSystemMotion().reduced(), isFalse);
    expect(asked, isEmpty);
  });

  test('a change of the setting on the Mac reaches whoever listens', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    final motion = MacSystemMotion();
    var heard = <bool>[];
    final listening = motion.changes.listen(
      (reduced) => heard = [...heard, reduced],
    );

    await macSays('changed', true);
    await macSays('changed', false);
    await macSays('something else', true);
    await macSays('changed', 'not a yes or no');
    await pumpEventQueue();

    expect(heard, [true, false]);
    await listening.cancel();
    await macSays('changed', true);
    await pumpEventQueue();
    expect(heard, [true, false]);
  });
}
