import 'dart:math';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_bank.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_palette.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';

export 'package:swiftie_quiz/domain/engine/snow/snow_bank.dart' show SnowShape;

const double _thinnestDrawn = 0.35;
const double _sampleSpacing = 2;
const List<double> _smoothing = [1, 2, 3, 4, 3, 2, 1];
const double _deepestLip = 1.5;
const double _lipShare = 0.25;
const double edgeCapLift = 2.4;
const double groundCapLift = 9;

void paintSnowBank(
  Canvas canvas,
  SnowBank bank, {
  required SnowPalette palette,
  required double capLift,
  Offset offset = Offset.zero,
  double visibleFrom = 0,
}) {
  final width = bank.width;
  if (width <= 0) {
    return;
  }
  final count = max(2, (width / _sampleSpacing).ceil() + 1);
  final xs = Float64List(count);
  final raw = Float64List(count);
  final edges = Float64List(count);
  for (var k = 0; k < count; k++) {
    final x = width * k / (count - 1);
    xs[k] = x;
    raw[k] = bank.depthAt(x);
    edges[k] = bank.edgeAt(x);
  }
  final depths = Float64List(count);
  const reach = 3;
  for (var k = 0; k < count; k++) {
    if (xs[k] < visibleFrom) {
      continue;
    }
    var sum = 0.0;
    var weight = 0.0;
    for (var t = -reach; t <= reach; t++) {
      final j = k + t;
      final w = _smoothing[t + reach];
      weight += w;
      if (j >= 0 && j < count) {
        sum += raw[j] * w;
      }
    }
    depths[k] = sum / weight;
  }
  final shade = Paint()
    ..color = palette.shade
    ..isAntiAlias = true;
  final cap = Paint()
    ..color = palette.cap
    ..isAntiAlias = true;
  final edgeColor = palette.edge;
  final line = edgeColor == null
      ? null
      : (Paint()
          ..color = edgeColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = SnowPalette.edgeWidth
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true);
  var k = 0;
  while (k < count) {
    if (depths[k] < _thinnestDrawn) {
      k++;
      continue;
    }
    final start = k;
    while (k < count && depths[k] >= _thinnestDrawn) {
      k++;
    }
    final end = k - 1;
    if (end <= start) {
      continue;
    }
    final body = Path();
    final top = Path();
    final upper = Path();
    for (var j = start; j <= end; j++) {
      final p = offset + Offset(xs[j], edges[j] - depths[j]);
      if (j == start) {
        body.moveTo(p.dx, p.dy);
        top.moveTo(p.dx, p.dy);
        upper.moveTo(p.dx, p.dy);
      } else {
        body.lineTo(p.dx, p.dy);
        top.lineTo(p.dx, p.dy);
        upper.lineTo(p.dx, p.dy);
      }
    }
    for (var j = end; j >= start; j--) {
      final lip = min(_deepestLip, depths[j] * _lipShare);
      body.lineTo(offset.dx + xs[j], offset.dy + edges[j] + lip);
      final lift = min(depths[j] / 2, capLift);
      upper.lineTo(offset.dx + xs[j], offset.dy + edges[j] - lift);
    }
    body.close();
    upper.close();
    canvas.drawPath(body, shade);
    if (line != null) {
      canvas.drawPath(top, line);
    }
    canvas.drawPath(upper, cap);
  }
}

class SnowLedge extends StatefulWidget {
  const SnowLedge({
    super.key,
    required this.shape,
    required this.cap,
    this.inset = 0,
    this.visibleFrom = 0,
    this.shedding = false,
    required this.child,
  });

  final SnowShape shape;
  final double cap;
  final double inset;
  final double visibleFrom;
  final bool shedding;
  final Widget child;

  @override
  State<SnowLedge> createState() => _SnowLedgeState();
}

class _SnowLedgeState extends State<SnowLedge> {
  SnowScene? _scene;
  SnowLedgeEdge? _edge;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow(SeasonalScope.of(context));
  }

  @override
  void didUpdateWidget(SnowLedge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shape != widget.shape || oldWidget.cap != widget.cap) {
      _replaceEdge(_scene);
    }
  }

  @override
  void dispose() {
    _edge?.dispose();
    super.dispose();
  }

  void _follow(SnowScene? scene) {
    if (identical(scene, _scene)) {
      return;
    }
    _replaceEdge(scene);
  }

  void _replaceEdge(SnowScene? scene) {
    _edge?.dispose();
    _scene = scene;
    _edge = scene == null
        ? null
        : SnowLedgeEdge(shape: widget.shape, cap: widget.cap);
  }

  @override
  Widget build(BuildContext context) {
    if (!SeasonalScope.covers(context)) {
      return widget.child;
    }
    final scene = _scene;
    final edge = _edge;
    final palette = scene == null
        ? null
        : SnowPalette.of(Theme.of(context).brightness, scene.era);
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: _LedgeAnchor(
                scene: scene,
                edge: edge,
                shedding: widget.shedding,
                child: CustomPaint(
                  painter: scene == null || edge == null || palette == null
                      ? null
                      : _LedgePainter(
                          scene: scene,
                          edge: edge,
                          palette: palette,
                          inset: widget.inset,
                          visibleFrom: widget.visibleFrom,
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LedgePainter extends CustomPainter {
  _LedgePainter({
    required this.scene,
    required this.edge,
    required this.palette,
    required this.inset,
    required this.visibleFrom,
  }) : super(repaint: Listenable.merge([edge.changes, scene.look]));

  final SnowScene scene;
  final SnowLedgeEdge edge;
  final SnowPalette palette;
  final double inset;
  final double visibleFrom;

  @override
  void paint(Canvas canvas, Size size) {
    edge.fit(width: size.width, inset: inset, visibleFrom: visibleFrom);
    paintSnowBank(
      canvas,
      edge.bank,
      palette: SnowPalette.of(palette.brightness, scene.era),
      capLift: edgeCapLift,
      offset: Offset(inset, 0),
      visibleFrom: edge.visibleFrom,
    );
  }

  @override
  bool shouldRepaint(_LedgePainter oldDelegate) =>
      !identical(oldDelegate.edge, edge) ||
      oldDelegate.palette != palette ||
      oldDelegate.inset != inset ||
      oldDelegate.visibleFrom != visibleFrom;
}

class _LedgeAnchor extends SingleChildRenderObjectWidget {
  const _LedgeAnchor({
    required this.scene,
    required this.edge,
    required this.shedding,
    super.child,
  });

  final SnowScene? scene;
  final SnowLedgeEdge? edge;
  final bool shedding;

  @override
  _RenderLedgeAnchor createRenderObject(BuildContext context) =>
      _RenderLedgeAnchor(scene: scene, edge: edge, shedding: shedding);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderLedgeAnchor renderObject,
  ) {
    renderObject
      ..place(scene, edge)
      ..shedding = shedding;
  }
}

class _RenderLedgeAnchor extends RenderProxyBox {
  _RenderLedgeAnchor({
    required this._scene,
    required this._edge,
    required this._shedding,
  });

  SnowScene? _scene;
  SnowLedgeEdge? _edge;
  bool _shedding;

  void place(SnowScene? scene, SnowLedgeEdge? edge) {
    if (identical(scene, _scene) && identical(edge, _edge)) {
      return;
    }
    if (attached) {
      _leave();
    }
    _scene = scene;
    _edge = edge;
    if (attached) {
      _join();
    }
  }

  set shedding(bool value) {
    _shedding = value;
    if (attached) {
      _edge?.shedding = value;
    }
  }

  void _join() {
    final scene = _scene;
    final edge = _edge;
    if (scene != null && edge != null) {
      scene.join(edge, this);
      edge.shedding = _shedding;
    }
  }

  void _leave() {
    final edge = _edge;
    if (edge != null) {
      _scene?.leave(edge);
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _join();
  }

  @override
  void detach() {
    _leave();
    super.detach();
  }
}
