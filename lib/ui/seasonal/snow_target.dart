import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:swiftie_quiz/ui/seasonal/seasonal_scope.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_scene.dart';

export 'package:swiftie_quiz/ui/seasonal/snow_scene.dart' show SnowTargetKind;

class SnowTargetBox extends StatefulWidget {
  const SnowTargetBox({
    super.key,
    required this.kind,
    required this.active,
    required this.child,
  });

  final SnowTargetKind kind;
  final bool active;
  final Widget child;

  @override
  State<SnowTargetBox> createState() => _SnowTargetBoxState();
}

class _SnowTargetBoxState extends State<SnowTargetBox> {
  SnowScene? _scene;
  SnowTargetSpot? _spot;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scene = SeasonalScope.of(context);
    if (!identical(scene, _scene)) {
      _scene = scene;
      _spot = scene == null
          ? null
          : SnowTargetSpot(kind: widget.kind, active: widget.active);
    }
  }

  @override
  void didUpdateWidget(SnowTargetBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind && _scene != null) {
      _spot = SnowTargetSpot(kind: widget.kind, active: widget.active);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!SeasonalScope.covers(context)) {
      return widget.child;
    }
    return _TargetAnchor(
      scene: _scene,
      spot: _spot,
      active: widget.active,
      child: widget.child,
    );
  }
}

class _TargetAnchor extends SingleChildRenderObjectWidget {
  const _TargetAnchor({
    required this.scene,
    required this.spot,
    required this.active,
    super.child,
  });

  final SnowScene? scene;
  final SnowTargetSpot? spot;
  final bool active;

  @override
  _RenderTargetAnchor createRenderObject(BuildContext context) =>
      _RenderTargetAnchor(scene: scene, spot: spot)..active = active;

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTargetAnchor renderObject,
  ) {
    renderObject
      ..place(scene, spot)
      ..active = active;
  }
}

class _RenderTargetAnchor extends RenderProxyBox {
  _RenderTargetAnchor({required this._scene, required this._spot});

  SnowScene? _scene;
  SnowTargetSpot? _spot;

  set active(bool value) => _spot?.active = value;

  void place(SnowScene? scene, SnowTargetSpot? spot) {
    if (identical(scene, _scene) && identical(spot, _spot)) {
      return;
    }
    if (attached) {
      _leave();
    }
    _scene = scene;
    _spot = spot;
    if (attached) {
      _join();
    }
  }

  void _join() {
    final spot = _spot;
    if (spot != null) {
      _scene?.joinTarget(spot, this);
    }
  }

  void _leave() {
    final spot = _spot;
    if (spot != null) {
      _scene?.leaveTarget(spot);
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
