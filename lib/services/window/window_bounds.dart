import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:window_manager/window_manager.dart';

Stream<Rect> windowBounds(WindowManager window) {
  late final StreamController<Rect> bounds;
  final listener = _BoundsListener(window, (rect) => bounds.add(rect));
  bounds = StreamController<Rect>.broadcast(
    onListen: () => window.addListener(listener),
    onCancel: () => window.removeListener(listener),
  );
  return bounds.stream;
}

final class _BoundsListener with WindowListener {
  _BoundsListener(this._window, this._report);

  final WindowManager _window;
  final void Function(Rect bounds) _report;
  bool _asking = false;
  bool _changedWhileAsking = false;

  @override
  void onWindowMove() => _changed();

  @override
  void onWindowMoved() => _changed();

  @override
  void onWindowResize() => _changed();

  @override
  void onWindowResized() => _changed();

  void _changed() {
    if (_asking) {
      _changedWhileAsking = true;
      return;
    }
    unawaited(_askUntilAnswered());
  }

  Future<void> _askUntilAnswered() async {
    _asking = true;
    try {
      do {
        _changedWhileAsking = false;
        final bounds = await _boundsOrNull();
        if (bounds != null) _report(bounds);
      } while (_changedWhileAsking);
    } finally {
      _asking = false;
    }
  }

  Future<Rect?> _boundsOrNull() async {
    try {
      return await _window.getBounds();
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

final windowBoundsProvider = Provider<Stream<Rect>>(
  (ref) => windowBounds(windowManager),
);
