import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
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
      if (_isScrollbarHit(entry)) {
        if (_scrollbarTakes(entry, global)) {
          return SnowSpot.control;
        }
        pastViewport = true;
        continue;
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
    _boxesOf(root, origin, _wordOrControl);

List<Rect> wordsOf(RenderObject root, RenderBox origin) =>
    _boxesOf(root, origin, _letters);

typedef _BoxesIn = List<Rect> Function(RenderBox box, bool holdsViewport);

List<Rect> _wordOrControl(RenderBox box, bool holdsViewport) {
  final control =
      box is RenderMouseRegion && !holdsViewport && box.size.width > 0;
  return _isWords(box) || control ? [Offset.zero & box.size] : const [];
}

List<Rect> _letters(RenderBox box, bool holdsViewport) {
  final lines = switch (box) {
    RenderParagraph(:final text) => box.getBoxesForSelection(
      _all(text.toPlainText(includeSemanticsLabels: false)),
    ),
    RenderEditable(:final plainText) => box.getBoxesForSelection(
      _all(plainText),
    ),
    _ => const <TextBox>[],
  };
  if (lines.isEmpty) {
    return const [];
  }
  final left = lines.map((line) => line.left).reduce(min);
  final right = lines.map((line) => line.right).reduce(max);
  final shown = Rect.fromLTRB(
    max(0, left),
    0,
    min(right, box.size.width),
    box.size.height,
  );
  return shown.width > 0 ? [shown] : const [];
}

TextSelection _all(String text) =>
    TextSelection(baseOffset: 0, extentOffset: text.length);

List<Rect> _boxesOf(RenderObject root, RenderBox origin, _BoxesIn boxesIn) {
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
      final found = boxesIn(object, holdsViewport);
      if (found.isNotEmpty) {
        final transform = object.getTransformTo(origin);
        boxes.insertAll(before, [
          for (final box in found) MatrixUtils.transformRect(transform, box),
        ]);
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

  static const Duration span = Duration(milliseconds: 140);

  final List<(Duration, Offset)> _samples = [];

  void add(Duration time, Offset at) {
    _samples.add((time, at));
    while (_samples.isNotEmpty && time - _samples.first.$1 > span) {
      _samples.removeAt(0);
    }
  }

  void clear() => _samples.clear();

  Offset velocity() {
    if (_samples.length < 2) {
      return Offset.zero;
    }
    final (firstTime, first) = _samples.first;
    final (lastTime, last) = _samples.last;
    final seconds = (lastTime - firstTime).inMicroseconds / 1e6;
    if (seconds <= 0) {
      return Offset.zero;
    }
    return (last - first) / seconds;
  }

  double peak() {
    var fastest = 0.0;
    for (var i = 1; i < _samples.length; i++) {
      final (beforeTime, before) = _samples[i - 1];
      final (time, at) = _samples[i];
      final seconds = (time - beforeTime).inMicroseconds / 1e6;
      if (seconds > 0) {
        fastest = max(fastest, (at - before).distance / seconds);
      }
    }
    return fastest;
  }
}
