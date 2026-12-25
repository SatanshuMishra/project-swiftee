import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

abstract interface class SystemMotion {
  Future<bool> reduced();

  Stream<bool> get changes;
}

const MethodChannel systemMotionChannel = MethodChannel(
  'swiftie_quiz/system_motion',
);

final class MacSystemMotion implements SystemMotion {
  late final StreamController<bool> _changes = StreamController<bool>.broadcast(
    onListen: () => systemMotionChannel.setMethodCallHandler(_heard),
    onCancel: () => systemMotionChannel.setMethodCallHandler(null),
  );

  @override
  Stream<bool> get changes => _changes.stream;

  @override
  Future<bool> reduced() async {
    if (defaultTargetPlatform != TargetPlatform.macOS) {
      return false;
    }
    try {
      return await systemMotionChannel.invokeMethod<bool>('reduced') ?? false;
    } on PlatformException catch (error, stackTrace) {
      _logFailure(error, stackTrace);
    } on MissingPluginException catch (error, stackTrace) {
      _logFailure(error, stackTrace);
    }
    return false;
  }

  Future<void> _heard(MethodCall call) async {
    final reduced = call.arguments;
    if (call.method == 'changed' && reduced is bool) {
      _changes.add(reduced);
    }
  }
}

void _logFailure(Object error, StackTrace stackTrace) => developer.log(
  'The system could not say whether it asks for less motion',
  name: 'swiftie_quiz.window',
  error: error,
  stackTrace: stackTrace,
);
