import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:swiftie_quiz/domain/engine/snow/flake_field.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_bank.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_pace.dart';
import 'package:swiftie_quiz/domain/engine/snow/snow_yard.dart';
import 'package:swiftie_quiz/domain/engine/snow/snowball.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_figures.dart';
import 'package:swiftie_quiz/ui/seasonal/snow_palette.dart';

enum SnowTargetKind { misu, snowMisu }

enum _Start { waiting, atOnce, gently }

double _smoothstep(double t) => t * t * (3 - 2 * t);

@immutable
final class SnowSplat {
  const SnowSplat({required this.x, required this.y, required this.age});

  static const double radius = 44;
  static const double opaqueFor = 1.6;
  static const double goneAt = 3.4;

  final double x;
  final double y;
  final double age;

  double get opacity => age <= opaqueFor
      ? 1
      : (1 - (age - opaqueFor) / (goneAt - opaqueFor)).clamp(0.0, 1.0);

  SnowSplat aged(double seconds) => SnowSplat(
    x: x,
    y: y + (4 + 26 * (age + seconds / 2)) * seconds,
    age: age + seconds,
  );
}

@immutable
final class StandingFigure {
  const StandingFigure({
    required this.kind,
    required this.figure,
    required this.box,
    required this.shown,
  });

  final SnowFigureKind kind;
  final SnowFigure figure;
  final Rect box;
  final double shown;
}

final class _FigureSlot {
  _FigureSlot(this.kind, {required this.waitLeft});

  final SnowFigureKind kind;
  double waitLeft;
  SnowFigure figure = const SnowFigure();
  Rect? place;
  Rect? box;
  double shown = 0;
}

@immutable
final class _MisuThrow {
  const _MisuThrow({required this.from, required this.to, required this.age});

  static const double flight = 0.55;
  static const double rise = 120;
  static const double startRadius = 9;
  static const double endRadius = 33;

  final Offset from;
  final Offset to;
  final double age;

  double get progress => (age / flight).clamp(0.0, 1.0);

  Offset get at {
    final t = progress;
    final straight = Offset.lerp(from, to, t)!;
    return straight.translate(0, -rise * 4 * t * (1 - t));
  }

  double get radius => startRadius + (endRadius - startRadius) * progress;

  _MisuThrow aged(double seconds) =>
      _MisuThrow(from: from, to: to, age: age + seconds);
}

final class _Notifier extends ChangeNotifier {
  void tell() => notifyListeners();
}

Rect _windowRectOf(RenderBox box) {
  if (!box.hasSize) {
    return Rect.zero;
  }
  return Rect.fromPoints(
    box.localToGlobal(Offset.zero),
    box.localToGlobal(box.size.bottomRight(Offset.zero)),
  );
}

final class SnowLedgeEdge {
  SnowLedgeEdge({required SnowShape shape, required double cap})
    : bank = SnowBank(shape: shape, cap: cap);

  final SnowBank bank;
  final _Notifier _changes = _Notifier();
  SnowScene? _scene;
  RenderBox? _render;
  Matrix4? _toLocal;
  double _inset = 0;
  double _visibleFrom = 0;
  bool _shedding = false;
  bool _filled = false;
  int _toldRevision = -1;
  bool _disposed = false;

  Listenable get changes => _changes;

  Rect get box {
    final render = _render;
    return render == null || !render.attached
        ? Rect.zero
        : _windowRectOf(render);
  }

  double get inset => _inset;

  double get visibleFrom => _visibleFrom;

  bool get shedding => _shedding;

  set shedding(bool value) {
    if (value == _shedding) {
      return;
    }
    _shedding = value;
    if (value) {
      _scene?._shed(this);
    }
  }

  void fit({
    required double width,
    required double inset,
    required double visibleFrom,
  }) {
    _inset = inset;
    final bankWidth = max(0.0, width - 2 * inset);
    final bankVisibleFrom = visibleFrom - inset;
    if (bankWidth == bank.width && bankVisibleFrom == _visibleFrom) {
      return;
    }
    _visibleFrom = bankVisibleFrom;
    bank.resize(bankWidth, visibleFrom: bankVisibleFrom);
    final scene = _scene;
    if (scene == null || scene._fillsNewEdges) {
      _fillNow();
    }
  }

  void _fillNow() {
    if (_filled || bank.width <= 0) {
      return;
    }
    _filled = true;
    if (!_shedding) {
      bank.fill(_scene?.startShare ?? SnowScene.joiningShare);
    }
  }

  void tell() {
    if (!_disposed) {
      _changes.tell();
    }
  }

  void dispose() {
    _disposed = true;
    _scene?.leave(this);
    _changes.dispose();
  }
}

final class SnowTargetSpot {
  SnowTargetSpot({required this.kind, required this.active});

  final SnowTargetKind kind;
  bool active;
  RenderBox? _render;

  Rect get box {
    final render = _render;
    return render == null || !render.attached
        ? Rect.zero
        : _windowRectOf(render);
  }
}

final class SnowScene {
  SnowScene({required Random random, int natural = 150, int loose = 240})
    : _random = random,
      _natural = natural,
      _capacity = natural + loose,
      flakes = FlakeField(random: random, natural: natural, loose: loose) {
    flakes.wanted = 0;
  }

  static const double joiningShare = 0.62;
  static const double stillShare = 0.85;
  static const double groundCap = 30;
  static const int edgeTakesOf = 4;
  static const int edgeTakesIn = 10;
  static const double gatherReach = 150;
  static const double figureFade = 0.3;
  static const int fewestBurst = 10;
  static const int mostBurst = 34;
  static const double burstPiece = 17;
  static const double moundShare = 0.35;
  static const double figureWaitAtOnce = 2;
  static const double figureWaitGently = 15;
  static const double powerSeconds = 3;
  static const double liftWait = 1.2;
  static const double liftSeconds = 12;
  static const double anywhereUntilBuilt = 0.3;
  static const double throwSpotNearest = 180;
  static const int throwSpotTries = 12;
  static const double pileDressedAfter = 1.4;
  static const double snowMisuDepth = 4;
  static const double snowMisuWiden = 0.35;

  final Random _random;
  final int _natural;
  final int _capacity;
  final FlakeField flakes;
  final SnowBank ground = SnowBank(shape: SnowShape.ground, cap: groundCap);
  final SnowPace pace = SnowPace();
  final List<SnowLedgeEdge> _edges = [];
  final List<SnowTargetSpot> _targets = [];
  final _Notifier _air = _Notifier();
  final _Notifier _groundChanges = _Notifier();
  final _Notifier _look = _Notifier();
  final _Notifier _figuresChanged = _Notifier();
  final _Notifier _wordsMoved = _Notifier();
  final _Notifier _yardChanged = _Notifier();
  final List<_FigureSlot> _figures = [];
  List<Snowball> _balls = const [];
  List<_MisuThrow> _misuThrows = const [];
  List<SnowSplat> _splats = const [];
  SnowballGrip? _grip;
  Offset? _gripAt;
  void Function(SnowTargetKind kind, Snowball ball)? onHit;
  final Float32List _rounding = Float32List(2);

  Size _size = Size.zero;
  RenderBox? origin;
  Color _era = SnowPalette.neutralEra;
  double _strength = 1;
  double startShare = joiningShare;
  bool _groundFilled = false;
  int _groundTold = -1;
  _Start _start = _Start.waiting;
  double _wanted = 0;
  double _sinceBegin = 0;
  bool _arriving = false;
  bool _scatterDue = false;
  int _scattered = 0;
  SnowYard _yard = const SnowYard();
  double _builtScale = 1;
  List<double> _restLinesTold = const [];
  Offset? _lastThrowSpot;
  int _steps = 0;
  int _cursor = 0;
  bool _disposed = false;

  Random get random => _random;

  int get naturalCount => _natural;

  List<Rect> _words = const [];

  List<Rect> get words => _words;

  set words(List<Rect> boxes) {
    if (listEquals(boxes, _words)) {
      return;
    }
    _words = List.unmodifiable(boxes);
    _wordsMoved.tell();
  }

  List<Rect> _text = const [];

  List<Rect> get text => _text;

  set text(List<Rect> boxes) {
    if (listEquals(boxes, _text)) {
      return;
    }
    _text = List.unmodifiable(boxes);
    _wordsMoved.tell();
  }

  Size get size => _size;

  int get steps => _steps;

  List<SnowLedgeEdge> get ledges => List.unmodifiable(_edges);

  List<SnowTargetSpot> get targets => List.unmodifiable(_targets);

  Listenable get air => _air;

  Listenable get groundChanges => _groundChanges;

  Listenable get look => _look;

  Listenable get figuresChanged => _figuresChanged;

  Listenable get wordsMoved => _wordsMoved;

  Listenable get yardChanged => _yardChanged;

  SnowYard get yard => _yard;

  double get builtScale => _builtScale;

  set builtScale(double value) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(value, 'builtScale', 'must be 0 or more');
    }
    _builtScale = value;
  }

  double get wanted => _wanted;

  set wanted(double value) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(value, 'wanted', 'must be 0 or more');
    }
    _wanted = value;
    _askFlakes();
  }

  double get power => switch (_start) {
    _Start.waiting => 0,
    _Start.atOnce => 1,
    _Start.gently => _arriving ? min(1.0, _sinceBegin / powerSeconds) : 1,
  };

  bool get arriving => _arriving;

  double get figureWait =>
      _start == _Start.gently ? figureWaitGently : figureWaitAtOnce;

  bool get _fillsNewEdges => switch (_start) {
    _Start.waiting => false,
    _Start.atOnce => true,
    _Start.gently => !_arriving,
  };

  double get _built => switch (_start) {
    _Start.waiting => 0,
    _Start.atOnce => 1,
    _Start.gently =>
      _arriving
          ? _smoothstep(
              ((_sinceBegin - liftWait) / liftSeconds).clamp(0.0, 1.0),
            )
          : 1,
  };

  bool get yardBusy => _yard.piles.any(
    (pile) =>
        !pile.standing || pile.sway != 0 || pile.sinceLanded < pileDressedAfter,
  );

  void begin({required bool gently}) {
    if (_start != _Start.waiting) {
      return;
    }
    _start = gently ? _Start.gently : _Start.atOnce;
    _sinceBegin = 0;
    _arriving = gently;
    _scatterDue = !gently;
    _askFlakes();
    if (!gently) {
      _fillGroundIfDue();
      for (final edge in _edges) {
        edge._fillNow();
      }
    }
  }

  double restLineAt(double x) =>
      _size.height - (ground.depthAt(x) * 0.5 - 2).clamp(2.0, 7.0);

  bool looseSnowballAt(Offset at) => _looseSnowballAt(at) != null;

  Offset nextThrowSpot(Size size) {
    Offset draw() => Offset(
      size.width * (0.15 + 0.7 * _random.nextDouble()),
      size.height * (0.14 + 0.51 * _random.nextDouble()),
    );
    var spot = draw();
    final last = _lastThrowSpot;
    if (last != null) {
      for (
        var tries = 0;
        tries < throwSpotTries && (spot - last).distance < throwSpotNearest;
        tries++
      ) {
        spot = draw();
      }
    }
    _lastThrowSpot = spot;
    return spot;
  }

  SnowballGrip? get grip => _grip;

  Offset? get gripAt => _gripAt;

  List<Snowball> get balls => List.unmodifiable([
    ..._balls,
    for (final thrown in _misuThrows)
      Snowball(
        x: thrown.at.dx,
        y: thrown.at.dy,
        vx: 0,
        vy: 0,
        radius: thrown.radius,
      ),
  ]);

  List<Snowball> get playerBalls => _balls;

  int get misuBalls => _misuThrows.length;

  List<SnowSplat> get splats => _splats;

  List<StandingFigure> get figures => List.unmodifiable([
    for (final slot in _figures)
      if (slot.box case final box?)
        StandingFigure(
          kind: slot.kind,
          figure: slot.figure,
          box: box,
          shown: slot.shown,
        ),
  ]);

  bool get figuresMoving => _figures.any(
    (slot) =>
        (slot.waitLeft <= 0 && slot.figure.moving) ||
        slot.place != slot.box ||
        slot.shown < 1,
  );

  bool get busy =>
      _grip != null ||
      _balls.isNotEmpty ||
      _misuThrows.isNotEmpty ||
      _splats.isNotEmpty ||
      figuresMoving ||
      yardBusy;

  void splatAt(double x, double y) {
    _splats = List.unmodifiable([..._splats, SnowSplat(x: x, y: y, age: 0)]);
    _air.tell();
  }

  void misuThrow({required Offset from, required Offset to}) {
    _misuThrows = List.unmodifiable([
      ..._misuThrows,
      _MisuThrow(from: from, to: to, age: 0),
    ]);
    _air.tell();
  }

  void clearMisuSnow() {
    _misuThrows = const [];
    _splats = const [];
    _air.tell();
  }

  void placeFigure(SnowFigureKind kind, Rect? place, {bool now = false}) {
    final slot = _slotOf(kind);
    final stands =
        slot.waitLeft <= 0 && (slot.figure.complete || slot.figure.fallen);
    final settled =
        slot.box == place &&
        slot.shown == (place == null ? 0 : 1) &&
        (place == null || stands);
    if (slot.place == place && (!now || settled)) {
      return;
    }
    slot.place = place;
    if (now) {
      slot.box = place;
      slot.shown = place == null ? 0 : 1;
      if (place != null && !stands) {
        slot.waitLeft = 0;
        slot.figure = const SnowFigure.standing();
      }
    }
    _figuresChanged.tell();
  }

  void removeFigures() {
    if (_figures.isEmpty) {
      return;
    }
    _figures.clear();
    _figuresChanged.tell();
  }

  void strikeFigure(SnowFigureKind kind, double vx) {
    final slot = _slotOf(kind);
    slot.figure = slot.figure.struck(vx);
    _figuresChanged.tell();
  }

  void nudgeFigures(double dx) {
    for (final slot in _figures) {
      slot.figure = slot.figure.nudged(dx);
    }
    _figuresChanged.tell();
  }

  void startGrip(Offset at) {
    final id = _looseSnowballAt(at);
    final (yard, radius) = id == null ? (_yard, null) : _yard.pickedUp(id);
    if (radius != null) {
      _yard = yard;
      _yardChanged.tell();
      _grip = SnowballGrip.pickedUp(radius);
    } else {
      _grip = const SnowballGrip();
    }
    _gripAt = at;
    _air.tell();
  }

  void holdGrip(Offset at, double seconds) {
    final grip = _grip;
    if (grip == null) {
      return;
    }
    _gripAt = at;
    if (grip.full) {
      _grip = grip.hold(seconds, strength: _strength);
      return;
    }
    final rolled = _roll(at, grip.radius, seconds, takes: grip.makesBall);
    if (rolled != null) {
      _grip = grip.hold(
        seconds,
        scooped: rolled,
        strength: _strength,
        rolling: true,
      );
      return;
    }
    final gathered = flakes.gather(
      x: at.dx,
      y: at.dy,
      reach: gatherReach,
      radius: grip.radius,
      seconds: seconds,
    );
    _grip = grip.hold(
      seconds,
      scooped: gathered / burstPiece,
      strength: _strength,
    );
  }

  Snowball? releaseGrip({
    required Offset at,
    required Offset velocity,
    required double peak,
    List<SnowTarget> targets = const [],
  }) {
    final grip = _grip;
    _grip = null;
    _gripAt = null;
    if (grip == null) {
      return null;
    }
    final ball = grip.release(
      x: at.dx,
      y: at.dy,
      vx: velocity.dx,
      vy: velocity.dy,
      peak: peak,
      targets: targets,
    );
    if (ball != null) {
      _balls = List.unmodifiable([..._balls, ball]);
    }
    _air.tell();
    return ball;
  }

  void dropGrip() {
    final at = _gripAt;
    if (_grip == null || at == null) {
      _grip = null;
      _gripAt = null;
      _air.tell();
      return;
    }
    releaseGrip(at: at, velocity: Offset.zero, peak: 0);
  }

  List<SnowTarget> activeTargets() => [
    for (final spot in _targets)
      if (spot.active && spot._render != null)
        () {
          final box = sceneRectOf(spot.box);
          return SnowTarget(
            id: spot.kind.name,
            left: box.left,
            top: box.top,
            width: box.width,
            height: box.height,
          );
        }(),
  ];

  Rect sceneRectOf(Rect window) {
    final origin = this.origin;
    if (origin == null || !origin.attached) {
      return window;
    }
    return Rect.fromPoints(
      origin.globalToLocal(window.topLeft),
      origin.globalToLocal(window.bottomRight),
    );
  }

  Color get era => _era;

  set era(Color value) {
    if (value == _era) {
      return;
    }
    _era = value;
    _look.tell();
  }

  double get strength => _strength;

  set strength(double value) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError.value(value, 'strength', 'must be 0 or more');
    }
    _strength = value;
  }

  void resize(Size size) {
    if (!size.width.isFinite ||
        !size.height.isFinite ||
        size.width < 0 ||
        size.height < 0) {
      throw ArgumentError.value(size, 'size', 'must be a finite size');
    }
    if (size == _size) {
      return;
    }
    final before = _size;
    _size = size;
    flakes.resize(size.width, size.height);
    ground.resize(size.width);
    if (before.width > 0 && size.width > 0 && _yard.piles.isNotEmpty) {
      _yard = _yard.resized(before.width, size.width);
      _yardChanged.tell();
    }
    _fillGroundIfDue();
    _scatterIfDue();
    _groundTold = ground.revision;
    _groundChanges.tell();
    _air.tell();
  }

  void _fillGroundIfDue() {
    if (_groundFilled || !_fillsNewEdges || _size.width <= 0) {
      return;
    }
    _groundFilled = true;
    ground.fill(startShare * _strength);
  }

  void join(SnowLedgeEdge edge, RenderBox render) {
    edge._scene = this;
    edge._render = render;
    if (!_edges.contains(edge)) {
      _edges.add(edge);
    }
  }

  void leave(SnowLedgeEdge edge) {
    _edges.remove(edge);
    if (identical(edge._scene, this)) {
      edge._render = null;
      edge._toLocal = null;
    }
  }

  void joinTarget(SnowTargetSpot spot, RenderBox render) {
    spot._render = render;
    if (!_targets.contains(spot)) {
      _targets.add(spot);
    }
  }

  void leaveTarget(SnowTargetSpot spot) {
    _targets.remove(spot);
    spot._render = null;
  }

  void step(double seconds) {
    if (!seconds.isFinite || seconds < 0) {
      throw ArgumentError.value(seconds, 'seconds', 'must be 0 or more');
    }
    _steps++;
    _stepArrival(seconds);
    _scatterIfDue();
    _scatterDue = false;
    for (final edge in _edges) {
      edge._toLocal = _toLocalOf(edge);
    }
    _cursor = 0;
    flakes.step(seconds, land: _land);
    ground.settle(seconds, strength: _strength);
    for (final edge in _edges) {
      edge.bank.settle(seconds, strength: _strength);
    }
    _stepBalls(seconds);
    _stepYard(seconds);
    _tellIfRestLinesMoved();
    _stepFigures(seconds);
    if (ground.revision != _groundTold) {
      _groundTold = ground.revision;
      _groundChanges.tell();
    }
    for (final edge in _edges.toList()) {
      if (edge.bank.revision != edge._toldRevision) {
        edge._toldRevision = edge.bank.revision;
        edge.tell();
      }
    }
    _air.tell();
  }

  void tellAll() {
    _groundTold = ground.revision;
    _groundChanges.tell();
    for (final edge in _edges.toList()) {
      edge._toldRevision = edge.bank.revision;
      edge.tell();
    }
    _air.tell();
  }

  void fillAll(double share) {
    _arriving = false;
    _groundFilled = true;
    ground.fill(share * _strength);
    for (final edge in _edges) {
      if (edge.bank.width > 0) {
        edge._filled = true;
      }
      if (!edge._shedding) {
        edge.bank.fill(share * _strength);
      }
    }
    _askFlakes();
    tellAll();
  }

  void _askFlakes() {
    final count = (_wanted * power).round();
    if (_start == _Start.gently && _arriving && _built < anywhereUntilBuilt) {
      flakes.wantAnywhere(count);
    } else {
      flakes.wanted = count;
    }
    _scatterIfDue();
  }

  void _scatterIfDue() {
    if (!_scatterDue || _size.isEmpty) {
      return;
    }
    final falling = flakes.falling;
    if (falling != _scattered) {
      _scattered = falling;
      flakes.scatter();
    }
  }

  void _stepArrival(double seconds) {
    if (!_arriving) {
      return;
    }
    _sinceBegin += seconds;
    _askFlakes();
    final lifting = _sinceBegin - liftWait;
    if (lifting > 0) {
      final share = joiningShare * _smoothstep(min(1.0, lifting / liftSeconds));
      ground.raise(share * _strength);
      for (final edge in _edges) {
        if (!edge._shedding) {
          edge.bank.raise(share);
        }
      }
    }
    if (_sinceBegin >= powerSeconds && lifting >= liftSeconds) {
      _arriving = false;
      _groundFilled = true;
      for (final edge in _edges) {
        if (edge.bank.width > 0) {
          edge._filled = true;
        }
      }
      _askFlakes();
    }
  }

  void brush({
    required Offset from,
    required Offset to,
    required double seconds,
  }) {
    final groundLoose = ground.brush(
      fromX: from.dx,
      fromY: from.dy - _size.height,
      toX: to.dx,
      toY: to.dy - _size.height,
      seconds: seconds,
    );
    _tossBack(
      ground,
      groundLoose,
      (point) => Offset(point.dx, point.dy + _size.height),
      Offset(to.dx - from.dx, to.dy - from.dy) / max(seconds, 1 / 120),
    );
    for (final edge in _edges.toList()) {
      final toLocal = _toLocalOf(edge);
      if (toLocal == null || edge.bank.width <= 0) {
        continue;
      }
      final a = MatrixUtils.transformPoint(toLocal, from);
      final b = MatrixUtils.transformPoint(toLocal, to);
      final loose = edge.bank.brush(
        fromX: a.dx - edge._inset,
        fromY: a.dy,
        toX: b.dx - edge._inset,
        toY: b.dy,
        seconds: seconds,
      );
      final toScene = _toSceneOf(edge);
      if (loose.isNotEmpty && toScene != null) {
        _tossBack(
          edge.bank,
          loose,
          (point) => MatrixUtils.transformPoint(
            toScene,
            Offset(point.dx + edge._inset, point.dy),
          ),
          Offset(to.dx - from.dx, to.dy - from.dy) / max(seconds, 1 / 120),
        );
      }
    }
  }

  void carry(Offset move) {
    flakes.carry(move.dx, move.dy);
    _tossBack(
      ground,
      ground.slosh(move.dx),
      (point) => Offset(point.dx, point.dy + _size.height),
      Offset(-move.dx * 4, -60),
    );
    for (final edge in _edges.toList()) {
      final toScene = _toSceneOf(edge);
      final loose = edge.bank.slosh(move.dx);
      if (toScene != null) {
        _tossBack(
          edge.bank,
          loose,
          (point) => MatrixUtils.transformPoint(
            toScene,
            Offset(point.dx + edge._inset, point.dy),
          ),
          Offset(-move.dx * 4, -60),
        );
      }
    }
  }

  void shake(double share) {
    flakes.swirl();
    _tossBack(
      ground,
      ground.shed(share),
      (point) => Offset(point.dx, point.dy + _size.height),
      null,
    );
    for (final edge in _edges.toList()) {
      final toScene = _toSceneOf(edge);
      final loose = edge.bank.shed(share);
      if (toScene != null) {
        _tossBack(
          edge.bank,
          loose,
          (point) => MatrixUtils.transformPoint(
            toScene,
            Offset(point.dx + edge._inset, point.dy),
          ),
          null,
        );
      }
    }
  }

  double toss({
    required Offset at,
    required Offset velocity,
    required double amount,
  }) => flakes.toss(
    x: at.dx,
    y: at.dy,
    vx: velocity.dx,
    vy: velocity.dy,
    amount: amount,
  );

  Matrix4? toLocalOf(RenderBox render) => _invert(_transformOf(render));

  Matrix4? toSceneOf(RenderBox render) => _transformOf(render);

  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    for (final edge in _edges.toList()) {
      leave(edge);
    }
    _targets.clear();
    _figures.clear();
    _air.dispose();
    _groundChanges.dispose();
    _look.dispose();
    _figuresChanged.dispose();
    _wordsMoved.dispose();
    _yardChanged.dispose();
  }

  _FigureSlot _slotOf(SnowFigureKind kind) {
    for (final slot in _figures) {
      if (slot.kind == kind) {
        return slot;
      }
    }
    final slot = _FigureSlot(kind, waitLeft: figureWait);
    _figures.add(slot);
    return slot;
  }

  void _stepFigures(double seconds) {
    var changed = false;
    for (final slot in _figures) {
      final before = slot.figure;
      if (slot.box != null && slot.waitLeft > 0) {
        slot.waitLeft = max(0, slot.waitLeft - seconds);
      } else if (before.moving) {
        slot.figure = before.step(seconds);
        changed = true;
      }
      if (slot.place != slot.box) {
        if (slot.box == null) {
          slot.box = slot.place;
          slot.shown = 0;
        } else {
          slot.shown = max(0, slot.shown - seconds / figureFade);
          if (slot.shown == 0) {
            slot.box = slot.place;
          }
        }
        changed = true;
      } else if (slot.box != null && slot.shown < 1) {
        slot.shown = min(1, slot.shown + seconds / figureFade);
        changed = true;
      }
    }
    if (changed) {
      _figuresChanged.tell();
    }
  }

  void _stepBalls(double seconds) {
    if (_splats.isNotEmpty) {
      _splats = List.unmodifiable([
        for (final splat in _splats)
          if (splat.age + seconds < SnowSplat.goneAt) splat.aged(seconds),
      ]);
    }
    if (_misuThrows.isNotEmpty) {
      final flying = <_MisuThrow>[];
      for (final thrown in _misuThrows) {
        final next = thrown.aged(seconds);
        if (next.progress >= 1) {
          splatAt(next.to.dx, next.to.dy);
        } else {
          flying.add(next);
        }
      }
      _misuThrows = List.unmodifiable(flying);
    }
    if (_balls.isEmpty) {
      return;
    }
    final targets = activeTargets();
    final flying = <Snowball>[];
    for (final ball in _balls) {
      final next = ball.step(seconds);
      final gone = next.thrown
          ? _thrownBallEnds(next, targets)
          : _droppedBallEnds(next);
      if (!gone) {
        flying.add(next);
      }
    }
    _balls = List.unmodifiable(flying);
  }

  bool _thrownBallEnds(Snowball ball, List<SnowTarget> targets) {
    final at = Offset(ball.x, ball.y);
    for (final target in targets) {
      if (ball.hits(target)) {
        final kind = SnowTargetKind.values.byName(target.id);
        _burst(at, ball.radius, Offset(ball.vx * 0.2, -80));
        switch (kind) {
          case SnowTargetKind.snowMisu:
            strikeFigure(SnowFigureKind.snowMisu, ball.vx);
          case SnowTargetKind.misu:
            break;
        }
        onHit?.call(kind, ball);
        return true;
      }
    }
    if (_builtScale > 0) {
      for (final pile in _yard.piles) {
        if (pile.standing && ball.hits(_pileTarget(pile))) {
          _yard = _yard.struck(pile.id, ball.vx);
          _yardChanged.tell();
          _burst(at, ball.radius, Offset(ball.vx * 0.2, -80));
          return true;
        }
      }
    }
    if (ball.y + ball.radius >= _groundTopAt(ball.x)) {
      _breakOnGround(ball);
      return true;
    }
    if (ball.x < 0 || ball.x > _size.width) {
      _burst(at, ball.radius, Offset(-ball.vx * 0.2, -60));
      return true;
    }
    return false;
  }

  bool _droppedBallEnds(Snowball ball) {
    final at = Offset(ball.x, ball.y);
    final snowMisu = _standingSnowMisu();
    if (snowMisu != null) {
      final widen = snowMisuWiden * ball.radius;
      final bottom = ball.y + ball.radius;
      if (ball.x >= snowMisu.left - widen &&
          ball.x <= snowMisu.right + widen &&
          bottom >= snowMisu.top + snowMisuDepth &&
          ball.y - ball.radius <= snowMisu.bottom) {
        _burst(at, ball.radius, Offset(ball.vx * 0.2, -80));
        strikeFigure(SnowFigureKind.snowMisu, ball.vx);
        onHit?.call(SnowTargetKind.snowMisu, ball);
        return true;
      }
    }
    final width = _size.width;
    if (width <= 0) {
      return ball.y - ball.radius > _size.height;
    }
    final met = _yard.meeting(ball.x, ball.radius, drawnAt: _builtScale);
    final restsOn = switch (met) {
      SnowStack(:final id) || SnowHit(:final id) => _pileTop(id),
      SnowGround() => restLineAt(ball.x.clamp(0, width)),
    };
    if (ball.y + ball.radius < restsOn) {
      return false;
    }
    if (_builtScale == 0) {
      _breakOnGround(ball);
      return true;
    }
    switch (met) {
      case SnowHit(:final id):
        _yard = _yard.struck(id, ball.vx);
        _burst(at, ball.radius, Offset(ball.vx * 0.2, -80));
      case SnowStack():
      case SnowGround():
        _yard = _yard.landed(
          x: ball.x,
          radius: ball.radius,
          width: width,
          drawnAt: _builtScale,
        );
    }
    _yardChanged.tell();
    return true;
  }

  double _groundTopAt(double x) =>
      _size.height - ground.depthAt(x.clamp(0, ground.width));

  void _breakOnGround(Snowball ball) {
    final x = ball.x.clamp(0.0, ground.width);
    ground.add(x, _burstAmount(ball.radius) * moundShare);
    _burst(
      Offset(ball.x, _groundTopAt(ball.x) - 2),
      ball.radius,
      Offset(ball.vx * 0.15, -120),
      share: 1 - moundShare,
    );
  }

  double _pileTop(int id) {
    for (final pile in _yard.piles) {
      if (pile.id == id) {
        return restLineAt(pile.x) - pile.height * _builtScale;
      }
    }
    throw StateError('the yard holds no pile $id');
  }

  SnowTarget _pileTarget(SnowPile pile) {
    final bottom = restLineAt(pile.x);
    final radius = pile.bottom * _builtScale;
    final height = pile.height * _builtScale;
    return SnowTarget(
      id: 'pile',
      left: pile.x - radius,
      top: bottom - height,
      width: 2 * radius,
      height: height,
    );
  }

  Rect? _standingSnowMisu() {
    for (final slot in _figures) {
      final box = slot.box;
      if (slot.kind == SnowFigureKind.snowMisu &&
          box != null &&
          slot.shown >= 0.5 &&
          slot.waitLeft <= 0 &&
          !slot.figure.fallen &&
          slot.figure.risen >= 0.5) {
        return box;
      }
    }
    return null;
  }

  int? _looseSnowballAt(Offset at) {
    if (_builtScale == 0) {
      return null;
    }
    for (final pile in _yard.piles) {
      if (!pile.standing || pile.snowman) {
        continue;
      }
      final radius = pile.bottom * _builtScale;
      final centre = Offset(pile.x, restLineAt(pile.x) - radius);
      if ((at - centre).distance <= radius) {
        return pile.id;
      }
    }
    return null;
  }

  void _stepYard(double seconds) {
    if (_yard.piles.isEmpty) {
      return;
    }
    final wasBusy = yardBusy;
    _yard = _yard.step(seconds);
    if (wasBusy || yardBusy) {
      _yardChanged.tell();
    }
  }

  void _tellIfRestLinesMoved() {
    final piles = _yard.piles;
    var moved = piles.length != _restLinesTold.length;
    for (var i = 0; !moved && i < piles.length; i++) {
      moved = restLineAt(piles[i].x) != _restLinesTold[i];
    }
    if (!moved) {
      return;
    }
    _restLinesTold = List.unmodifiable([
      for (final pile in piles) restLineAt(pile.x),
    ]);
    _yardChanged.tell();
  }

  double? _roll(
    Offset at,
    double radius,
    double seconds, {
    required bool takes,
  }) {
    var touched = false;
    var scooped = 0.0;
    if (ground.width > 0 && at.dx >= 0 && at.dx <= ground.width) {
      final local = at.dy - _size.height;
      if (local + radius > -ground.depthAt(at.dx)) {
        touched = true;
        if (takes) {
          scooped += ground.roll(
            x: at.dx,
            y: local,
            radius: radius,
            seconds: seconds,
          );
        }
      }
    }
    for (final edge in _edges) {
      final toLocal = _toLocalOf(edge);
      final bank = edge.bank;
      if (toLocal == null || edge._shedding || bank.width <= 0) {
        continue;
      }
      final local = MatrixUtils.transformPoint(toLocal, at);
      final x = local.dx - edge._inset;
      if (x < max(0.0, edge._visibleFrom) || x > bank.width) {
        continue;
      }
      final line = bank.edgeAt(x);
      final surface = line - bank.depthAt(x);
      if (local.dy + radius <= surface || local.dy - radius >= line) {
        continue;
      }
      touched = true;
      if (takes) {
        scooped += bank.roll(
          x: x,
          y: local.dy,
          radius: radius,
          seconds: seconds,
        );
      }
    }
    return touched ? scooped : null;
  }

  double _burstAmount(double radius) =>
      (radius * 1.4).round().clamp(fewestBurst, mostBurst) * burstPiece;

  void _burst(Offset at, double radius, Offset velocity, {double share = 1}) {
    final amount = _burstAmount(radius) * share;
    final left = toss(at: at, velocity: velocity, amount: amount);
    if (left > 0 && ground.width > 0) {
      ground.add(at.dx.clamp(0, ground.width), left);
    }
  }

  void _shed(SnowLedgeEdge edge) {
    final toScene = _toSceneOf(edge);
    final loose = edge.bank.shed(1);
    if (toScene == null || loose.isEmpty) {
      return;
    }
    final middle = Offset(
      edge.bank.width / 2 + edge._inset,
      edge.bank.width / 2,
    );
    for (final piece in loose) {
      final local = Offset(piece.x + edge._inset, piece.y);
      final at = MatrixUtils.transformPoint(toScene, local);
      final fromMiddle = local - middle;
      final velocity = Offset(-fromMiddle.dy, fromMiddle.dx) * 2.2;
      final left = toss(at: at, velocity: velocity, amount: piece.amount);
      if (left > 0) {
        edge.bank.add(piece.x, left);
      }
    }
  }

  void _tossBack(
    SnowBank bank,
    List<LooseSnow> loose,
    Offset Function(Offset local) toScene,
    Offset? velocity,
  ) {
    for (final piece in loose) {
      final at = toScene(Offset(piece.x, piece.y));
      final kick =
          velocity ??
          Offset(
            (_random.nextDouble() * 2 - 1) * 160,
            -120 - _random.nextDouble() * 220,
          );
      final left = toss(
        at: at,
        velocity: Offset(kick.dx * 0.6, min(kick.dy * 0.6, -40)),
        amount: piece.amount,
      );
      if (left > 0) {
        bank.add(piece.x.clamp(0, bank.width), left);
      }
    }
  }

  Matrix4? _transformOf(RenderBox render) {
    if (!render.attached || !render.hasSize) {
      return null;
    }
    final origin = this.origin;
    final target = origin != null && origin.attached ? origin : null;
    return render.getTransformTo(target);
  }

  Matrix4? _toSceneOf(SnowLedgeEdge edge) {
    final render = edge._render;
    return render == null ? null : _transformOf(render);
  }

  Matrix4? _toLocalOf(SnowLedgeEdge edge) {
    final render = edge._render;
    return render == null ? null : toLocalOf(render);
  }

  static Matrix4? _invert(Matrix4? transform) {
    if (transform == null) {
      return null;
    }
    final flat = PointerEvent.removePerspectiveTransform(transform);
    final determinant = flat.determinant();
    if (!determinant.isFinite || determinant.abs() < 1e-6) {
      return null;
    }
    return Matrix4.tryInvert(flat);
  }

  int _indexOf(double x, double y) {
    _rounding[0] = x;
    _rounding[1] = y;
    final rx = _rounding[0];
    final ry = _rounding[1];
    final xs = flakes.x;
    final ys = flakes.y;
    for (var i = _cursor; i < _capacity; i++) {
      if (xs[i] == rx && ys[i] == ry) {
        _cursor = i + 1;
        return i;
      }
    }
    for (var i = 0; i < _cursor && i < _capacity; i++) {
      if (xs[i] == rx && ys[i] == ry) {
        return i;
      }
    }
    return -1;
  }

  bool _land(double x, double fromY, double toY, double amount) {
    final index = _indexOf(x, toY);
    final loose = index >= _natural;
    final edgesTake =
        loose || (index >= 0 && index % edgeTakesIn < edgeTakesOf);
    if (edgesTake) {
      for (final edge in _edges) {
        if (_lands(edge, x, fromY, toY, amount)) {
          return true;
        }
      }
    }
    if (x < 0 || x > ground.width) {
      return false;
    }
    final surface = -ground.depthAt(x);
    final from = fromY - _size.height;
    final to = toY - _size.height;
    if (from <= surface && to >= surface) {
      ground.add(x, amount);
      return true;
    }
    return false;
  }

  bool _lands(
    SnowLedgeEdge edge,
    double x,
    double fromY,
    double toY,
    double amount,
  ) {
    final toLocal = edge._toLocal;
    final bank = edge.bank;
    if (toLocal == null || edge._shedding || bank.width <= 0) {
      return false;
    }
    final a = MatrixUtils.transformPoint(toLocal, Offset(x, fromY));
    final b = MatrixUtils.transformPoint(toLocal, Offset(x, toY));
    final ax = a.dx - edge._inset;
    final bx = b.dx - edge._inset;
    final leftEnd = max(0.0, edge._visibleFrom);
    if (bx < leftEnd || bx > bank.width || ax < leftEnd || ax > bank.width) {
      return false;
    }
    if (b.dy <= a.dy) {
      return false;
    }
    final surfaceA = bank.edgeAt(ax) - bank.depthAt(ax);
    final surfaceB = bank.edgeAt(bx) - bank.depthAt(bx);
    if (a.dy > surfaceA || b.dy < surfaceB) {
      return false;
    }
    bank.add(bx, amount);
    return true;
  }
}
