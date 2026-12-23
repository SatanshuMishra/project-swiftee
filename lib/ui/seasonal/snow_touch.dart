import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

enum SnowSpot { open, words, control }

bool _isWords(RenderObject target) =>
    target is RenderParagraph || target is RenderEditable;

bool _isScrollbarHit(HitTestEntry entry) {
  final target = entry.target;
  if (target is! RenderCustomPaint) {
    return false;
  }
  final painter = target.foregroundPainter;
  if (painter is! ScrollbarPainter) {
    return false;
  }
  return true;
}

SnowSpot spotAt(Iterable<RenderBox> layers, Offset global) {
  for (final layer in layers) {
    if (!layer.attached || !layer.hasSize) {
      continue;
    }
    final result = BoxHitTestResult();
    final local = layer.globalToLocal(global);
    if (!layer.hitTest(result, position: local)) {
      continue;
    }
    var pastViewport = false;
    for (final entry in result.path) {
      final target = entry.target;
      if (target is! RenderObject) {
        continue;
      }
      if (_isWords(target)) {
        return SnowSpot.words;
      }
      if (_isScrollbarHit(entry) && _scrollbarTakes(entry, global)) {
        return SnowSpot.control;
      }
      if (target is RenderAbstractViewport) {
        pastViewport = true;
        continue;
      }
      if (target is RenderMouseRegion && !pastViewport) {
        return SnowSpot.control;
      }
    }
  }
  return SnowSpot.open;
}

bool _scrollbarTakes(HitTestEntry entry, Offset global) {
  final target = entry.target as RenderCustomPaint;
  final painter = target.foregroundPainter! as ScrollbarPainter;
  final local = target.globalToLocal(global);
  return painter.hitTestInteractive(local, PointerDeviceKind.mouse);
}

List<Rect> wordsAndControls(RenderObject root, RenderBox origin) =>
    _boxesOf(root, origin, controls: true);

List<Rect> wordsOf(RenderObject root, RenderBox origin) =>
    _boxesOf(root, origin, controls: false);

List<Rect> _boxesOf(
  RenderObject root,
  RenderBox origin, {
  required bool controls,
}) {
  final boxes = <Rect>[];
  bool visit(RenderObject object) {
    var holdsViewport = object is RenderAbstractViewport;
    final before = boxes.length;
    object.visitChildren((child) {
      if (visit(child)) {
        holdsViewport = true;
      }
    });
    if (object is RenderBox && object.hasSize && object.attached) {
      final control =
          controls &&
          object is RenderMouseRegion &&
          !holdsViewport &&
          object.size.width > 0;
      if (_isWords(object) || control) {
        final transform = object.getTransformTo(origin);
        boxes.insert(
          before,
          MatrixUtils.transformRect(transform, Offset.zero & object.size),
        );
      }
    }
    return holdsViewport;
  }

  if (root.attached) {
    visit(root);
  }
  return List.unmodifiable(boxes);
}

final class PointerTrail {
  PointerTrail();

  static const Duration span = Duration(milliseconds: 80);

  final List<(Duration, Offset)> _samples = [];

  void add(Duration time, Offset at) {
    _samples.add((time, at));
    while (_samples.length > 2 && time - _samples.first.$1 > span) {
      _samples.removeAt(0);
    }
  }

  void clear() => _samples.clear();

  Offset velocity() {
    if (_samples.length < 2) {
      return Offset.zero;
    }
    final (lastTime, last) = _samples.last;
    var first = _samples.first;
    for (final sample in _samples) {
      if (lastTime - sample.$1 <= span) {
        first = sample;
        break;
      }
    }
    final seconds = (lastTime - first.$1).inMicroseconds / 1e6;
    if (seconds <= 0) {
      return Offset.zero;
    }
    return (last - first.$2) / seconds;
  }
}
