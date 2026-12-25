import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swiftie_quiz/services/window/system_motion.dart';

final systemMotionProvider = Provider<SystemMotion>((ref) => MacSystemMotion());

final systemReducedMotionProvider =
    NotifierProvider<SystemReducedMotionController, bool>(
      SystemReducedMotionController.new,
    );

class SystemReducedMotionController extends Notifier<bool> {
  @override
  bool build() {
    final motion = ref.watch(systemMotionProvider);
    final heard = motion.changes.listen((reduced) => state = reduced);
    ref.onDispose(heard.cancel);
    unawaited(_ask(motion));
    return false;
  }

  Future<void> _ask(SystemMotion motion) async {
    final reduced = await motion.reduced();
    if (ref.mounted) {
      state = reduced;
    }
  }
}
