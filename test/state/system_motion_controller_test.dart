import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swiftie_quiz/services/window/system_motion.dart';
import 'package:swiftie_quiz/state/system_motion_controller.dart';

final class _Motion implements SystemMotion {
  _Motion({required this.now});

  final StreamController<bool> _changes = StreamController<bool>.broadcast();
  bool now;

  @override
  Future<bool> reduced() async => now;

  @override
  Stream<bool> get changes => _changes.stream;

  bool get listenedTo => _changes.hasListener;

  void change({required bool reduced}) {
    now = reduced;
    _changes.add(reduced);
  }
}

void main() {
  test('motion counts as full until the system has answered', () async {
    final motion = _Motion(now: true);
    final container = ProviderContainer.test(
      overrides: [systemMotionProvider.overrideWithValue(motion)],
    );

    expect(container.read(systemReducedMotionProvider), isFalse);
    await pumpEventQueue();
    expect(container.read(systemReducedMotionProvider), isTrue);
  });

  test('a change of the system setting is followed while the app is open, '
      'and no longer once nothing watches', () async {
    final motion = _Motion(now: false);
    final container = ProviderContainer.test(
      overrides: [systemMotionProvider.overrideWithValue(motion)],
    );
    final watching = container.listen(systemReducedMotionProvider, (_, _) {});
    await pumpEventQueue();
    expect(watching.read(), isFalse);

    motion.change(reduced: true);
    await pumpEventQueue();
    expect(watching.read(), isTrue);

    motion.change(reduced: false);
    await pumpEventQueue();
    expect(watching.read(), isFalse);

    container.dispose();
    expect(motion.listenedTo, isFalse);
  });
}
