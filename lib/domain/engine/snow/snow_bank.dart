import 'dart:math' as math;
import 'dart:typed_data';

enum SnowShape { flat, round, ears, ground }

final class LooseSnow {
  const LooseSnow({required this.x, required this.y, required this.amount});

  final double x;
  final double y;
  final double amount;
}

typedef _WavePhases = ({double a, double b, double c});

class SnowBank {
  SnowBank({required this.shape, required double cap, math.Random? random})
    : cap = _validCap(cap),
      _phases = _phasesFrom(
        random ?? math.Random(_defaultSeed(shape, _validCap(cap))),
      );

  static const double _pixelsPerColumn = 3;
  static const int _rimColumns = 6;
  static const double _wideEdge = 300;
  static const double _wideMoundStretch = 0.5;
  static const double _roundHoldingShare = 0.9;
  static const double _earDip = 0.15;
  static const double _settledAfter = 0.5;
  static const double _finished = 0.02;
  static const int _landingReach = 4;
  static const double _arrivalPerSecond = 1.6;
  static const int _slopePasses = 2;
  static const double _slopeShare = 0.25;
  static const double _groundSlope = 2.1;
  static const double _edgeSlope = 1.5;
  static const double _sinksAbove = 1.15;
  static const double _sinkPerSecond = _arrivalPerSecond;
  static const double _endRoom = 1.6;
  static const double _brushStep = 3;
  static const double _brushDepthUnderEdge = 9;
  static const int _groundBrushReach = 6;
  static const int _edgeBrushReach = 4;
  static const double _brushGrip = 0.85;
  static const double _stillSpeed = 150;
  static const double _throwingSpeed = 1400;
  static const double _mostThrown = 0.6;
  static const double _straightUpOrDown = 0.2;
  static const int _groundPileColumns = 16;
  static const int _edgePileColumns = 9;
  static const double _groundPileGrowth = 1.12;
  static const double _groundPileRoom = 4;
  static const double _edgePileGrowth = 1.4;
  static const double _edgePileRoom = 1.5;
  static const double _carriedShare = 0.35;
  static const double _carriedFadePerSecond = 3;
  static const double _groundLooseKeeps = 0.35;
  static const double _rollReach = 0.94;
  static const double _rollPerSecond = 18;
  static const double _mostSloshed = 0.42;
  static const double _fullSloshPush = 16;
  static const double _farSloshPush = 8;
  static const int _shedGroupColumns = 6;

  final SnowShape shape;
  final double cap;
  final _WavePhases _phases;

  double _width = 0;
  double _visibleFrom = 0;
  int _columns = 0;
  int _revision = 0;
  Float32List _depths = Float32List(0);
  Float32List _incoming = Float32List(0);
  Float32List _shares = Float32List(0);
  Float32List _scratch = Float32List(0);
  Float32List? _reference;
  double _heldFor = 0;
  double _carried = 0;

  double get width => _width;

  int get revision => _revision;

  double get amount {
    var sum = 0.0;
    for (var j = 0; j < _columns; j++) {
      sum += _depths[j];
    }
    return sum * _columnWidth;
  }

  double get _columnWidth => _columns == 0 ? 0 : _width / _columns;

  bool get _onGround => shape == SnowShape.ground;

  void resize(double width, {double visibleFrom = 0}) {
    if (!width.isFinite || width < 0) {
      throw ArgumentError.value(
        width,
        'width',
        'must be finite and not below 0',
      );
    }
    if (!visibleFrom.isFinite) {
      throw ArgumentError.value(visibleFrom, 'visibleFrom', 'must be finite');
    }
    final reference = _reference ?? Float32List.fromList(_depths);
    final oldDepths = _depths;
    final oldIncoming = _incoming;
    final columns = width > 0 ? (width / _pixelsPerColumn).ceil() : 0;
    _width = width;
    _visibleFrom = visibleFrom;
    _columns = columns;
    _depths = Float32List(columns);
    _incoming = Float32List(columns);
    _shares = Float32List(columns);
    _scratch = Float32List(columns);
    _heldFor = 0;
    _coverReference(reference);
    _reference = reference;
    for (var j = 0; j < columns; j++) {
      if (_visible(j)) {
        final share = (j + 0.5) / columns;
        _shares[j] = _shareOf(j);
        _depths[j] = _sample(reference, share);
        _incoming[j] = _sample(oldIncoming, share);
      }
    }
    if (_differs(oldDepths, _depths)) {
      _revision++;
    }
  }

  double edgeAt(double x) {
    if (_width <= 0) {
      return 0;
    }
    switch (shape) {
      case SnowShape.flat:
      case SnowShape.ground:
        return 0;
      case SnowShape.round:
        final r = _width / 2;
        final dx = (x - r).clamp(-r, r);
        return r - math.sqrt(r * r - dx * dx);
      case SnowShape.ears:
        final u = (x / _width).clamp(0.0, 1.0);
        return _earDip * _width * math.sin(math.pi * u);
    }
  }

  double depthAt(double x) {
    if (_columns == 0 || x < _visibleFrom || x < 0 || x > _width) {
      return 0;
    }
    return _sample(_depths, x / _width);
  }

  void fill(double share) {
    if (!share.isFinite || share < 0) {
      throw ArgumentError.value(
        share,
        'share',
        'must be finite and not below 0',
      );
    }
    var changed = false;
    for (var j = 0; j < _columns; j++) {
      final old = _depths[j];
      _depths[j] = _shares[j] * share;
      _incoming[j] = 0;
      changed = changed || _depths[j] != old;
    }
    _reference = null;
    if (changed) {
      _revision++;
    }
  }

  void add(double x, double amount) {
    if (!x.isFinite) {
      throw ArgumentError.value(x, 'x', 'must be finite');
    }
    if (!amount.isFinite || amount < 0) {
      throw ArgumentError.value(
        amount,
        'amount',
        'must be finite and not below 0',
      );
    }
    if (_columns == 0 || amount == 0) {
      return;
    }
    final centre = _columnAt(x);
    final first = math.max(0, centre - _landingReach);
    final last = math.min(_columns - 1, centre + _landingReach);
    var room = 0.0;
    for (var j = first; j <= last; j++) {
      room += _landingRoomAt(j);
    }
    if (room <= 0) {
      return;
    }
    final taken = math.min(1.0, amount / _columnWidth / room);
    for (var j = first; j <= last; j++) {
      final roomHere = _landingRoomAt(j);
      if (roomHere > 0) {
        _incoming[j] += roomHere * taken;
      }
    }
  }

  void settle(double seconds, {double strength = 1}) {
    _checkSeconds(seconds);
    if (!strength.isFinite || strength < 0) {
      throw ArgumentError.value(
        strength,
        'strength',
        'must be finite and not below 0',
      );
    }
    if (_columns == 0 || seconds == 0) {
      return;
    }
    _heldFor += seconds;
    if (_heldFor >= _settledAfter) {
      _reference = null;
    }
    var changed = _arrive(1 - math.exp(-_arrivalPerSecond * seconds));
    for (var pass = 0; pass < _slopePasses; pass++) {
      changed = _slope() || changed;
    }
    changed =
        _sink(1 - math.exp(-_sinkPerSecond * seconds), strength) || changed;
    if (!_onGround) {
      changed = _dropFromEnds(strength) || changed;
    }
    final carried = _carried * math.exp(-_carriedFadePerSecond * seconds);
    _carried = carried < _finished ? 0 : carried;
    if (changed) {
      _reference = null;
      _revision++;
    }
  }

  List<LooseSnow> brush({
    required double fromX,
    required double fromY,
    required double toX,
    required double toY,
    required double seconds,
  }) {
    _checkFinite(fromX, 'fromX');
    _checkFinite(fromY, 'fromY');
    _checkFinite(toX, 'toX');
    _checkFinite(toY, 'toY');
    _checkSeconds(seconds);
    if (_columns == 0) {
      return const [];
    }
    final dx = toX - fromX;
    final dy = toY - fromY;
    final distance = math.sqrt(dx * dx + dy * dy);
    final speed = seconds > 0
        ? distance / seconds
        : (distance > 0 ? double.infinity : 0.0);
    final thrownShare =
        _mostThrown *
        ((speed - _stillSpeed) / (_throwingSpeed - _stillSpeed)).clamp(
          0.0,
          1.0,
        );
    final sideways = distance > 0 ? dx / distance : 0.0;
    final direction = sideways.abs() < _straightUpOrDown
        ? 0
        : sideways.sign.toInt();
    final reach = _onGround ? _groundBrushReach : _edgeBrushReach;
    final pileColumns = _onGround ? _groundPileColumns : _edgePileColumns;
    final steps = math.max(1, (distance / _brushStep).ceil());
    final columnWidth = _columnWidth;
    final loose = <LooseSnow>[];
    var carried = _carried;
    var changed = false;
    for (var s = 1; s <= steps; s++) {
      final px = fromX + dx * s / steps;
      final py = fromY + dy * s / steps;
      if (px < 0 || px > _width || px < _visibleFrom) {
        continue;
      }
      final edge = edgeAt(px);
      final surface = edge - depthAt(px);
      if (py <= surface || py > edge + _brushDepthUnderEdge) {
        continue;
      }
      final column = _columnAt(px);
      final taken = _take(column, py, reach);
      if (taken <= 0 && carried <= 0) {
        continue;
      }
      final thrown = taken * thrownShare;
      final piling = taken - thrown + carried;
      final laid = _lay(column, direction, piling, pileColumns);
      final unfit = math.max(0.0, piling - laid);
      carried = unfit * _carriedShare;
      changed = changed || taken > 0 || laid > 0;
      if (thrown > 0) {
        loose.add(_looseFromBrush(px, thrown * columnWidth));
      }
      final leaving = unfit - carried;
      if (leaving > 0) {
        final ahead = px + direction * (pileColumns + 1) / 2 * columnWidth;
        loose.add(
          _looseFromBrush(
            ahead.clamp(_leftEnd, _width).toDouble(),
            leaving * columnWidth,
          ),
        );
      }
    }
    _carried = carried < _finished ? 0 : carried;
    if (changed) {
      _reference = null;
      _revision++;
    }
    return List.unmodifiable(loose);
  }

  double roll({
    required double x,
    required double y,
    required double radius,
    required double seconds,
  }) {
    _checkFinite(x, 'x');
    _checkFinite(y, 'y');
    if (!radius.isFinite || radius < 0) {
      throw ArgumentError.value(
        radius,
        'radius',
        'must be finite and not below 0',
      );
    }
    _checkSeconds(seconds);
    if (_columns == 0 || radius == 0 || seconds == 0) {
      return 0;
    }
    final share = 1 - math.exp(-_rollPerSecond * seconds);
    final reach = _rollReach * radius;
    final columnWidth = _columnWidth;
    final first = _columnAt(x - reach);
    final last = _columnAt(x + reach);
    var taken = 0.0;
    for (var j = first; j <= last; j++) {
      final depth = _depths[j];
      final cx = (j + 0.5) * columnWidth;
      final offset = cx - x;
      if (depth <= 0 || offset.abs() > reach) {
        continue;
      }
      final underside = y + math.sqrt(radius * radius - offset * offset);
      final sunk = underside - (edgeAt(cx) - depth);
      if (sunk <= 0) {
        continue;
      }
      _depths[j] = depth - _eased(math.min(depth, sunk), share);
      taken += depth - _depths[j];
    }
    if (taken > 0) {
      _reference = null;
      _revision++;
    }
    return taken * columnWidth;
  }

  void raise(double share) {
    if (!share.isFinite || share < 0) {
      throw ArgumentError.value(
        share,
        'share',
        'must be finite and not below 0',
      );
    }
    var changed = false;
    for (var j = 0; j < _columns; j++) {
      final floor = _shares[j] * share;
      if (_depths[j] < floor) {
        final old = _depths[j];
        _depths[j] = floor;
        changed = changed || _depths[j] != old;
      }
    }
    if (changed) {
      _reference = null;
      _revision++;
    }
  }

  List<LooseSnow> slosh(double push) {
    if (!push.isFinite) {
      throw ArgumentError.value(push, 'push', 'must be finite');
    }
    if (_columns == 0 || push == 0) {
      return const [];
    }
    final direction = push > 0 ? -1 : 1;
    final share = _mostSloshed * (push.abs() / _fullSloshPush).clamp(0.0, 1.0);
    final shift = push.abs() > _farSloshPush ? 2 : 1;
    final before = _sum(_depths);
    for (var j = 0; j < _columns; j++) {
      _scratch[j] = _depths[j];
    }
    var offLeft = 0.0;
    var offRight = 0.0;
    for (var j = 0; j < _columns; j++) {
      if (_depths[j] <= 0) {
        continue;
      }
      final part = _depths[j] * share;
      final target = j + direction * shift;
      if (_holds(target)) {
        _scratch[j] -= part;
        _scratch[target] += part;
      } else if (shape != SnowShape.ground) {
        _scratch[j] -= part;
        if (direction < 0) {
          offLeft += part;
        } else {
          offRight += part;
        }
      }
    }
    var changed = false;
    for (var j = 0; j < _columns; j++) {
      changed = changed || _depths[j] != _scratch[j];
      _depths[j] = _scratch[j];
    }
    _reference = null;
    if (changed) {
      _revision++;
    }
    final leaving = offLeft + offRight;
    if (leaving <= 0) {
      return const [];
    }
    final lost = (before - _sum(_depths)) * _columnWidth / leaving;
    return List.unmodifiable([
      if (offLeft > 0) _looseAt(_leftEnd, offLeft * lost),
      if (offRight > 0) _looseAt(_width, offRight * lost),
    ]);
  }

  List<LooseSnow> shed(double share) {
    if (!share.isFinite || share < 0 || share > 1) {
      throw ArgumentError.value(share, 'share', 'must be between 0 and 1');
    }
    if (_columns == 0 || share == 0) {
      return const [];
    }
    final columnWidth = _columnWidth;
    final loose = <LooseSnow>[];
    for (var start = 0; start < _columns; start += _shedGroupColumns) {
      final end = math.min(_columns, start + _shedGroupColumns);
      var removed = 0.0;
      for (var j = start; j < end; j++) {
        final old = _depths[j];
        if (old <= 0) {
          continue;
        }
        _depths[j] = old - old * share;
        removed += old - _depths[j];
      }
      if (removed > 0) {
        loose.add(
          _looseAt((start + end) / 2 * columnWidth, removed * columnWidth),
        );
      }
    }
    _reference = null;
    if (loose.isNotEmpty) {
      _revision++;
    }
    return List.unmodifiable(loose);
  }

  double get _leftEnd => math.max(0, _visibleFrom);

  LooseSnow _looseAt(double x, double amount) =>
      LooseSnow(x: x, y: edgeAt(x) - depthAt(x), amount: amount);

  LooseSnow _looseFromBrush(double x, double amount) => _onGround
      ? LooseSnow(
          x: x,
          y: edgeAt(x) - depthAt(x),
          amount: amount * _groundLooseKeeps,
        )
      : LooseSnow(x: x, y: edgeAt(x) + _brushDepthUnderEdge, amount: amount);

  bool _visible(int j) => (j + 0.5) * _columnWidth >= _visibleFrom;

  bool _holds(int j) => j >= 0 && j < _columns && _visible(j);

  bool _rests(int j) => j >= 0 && j < _columns && _shares[j] > 0;

  int _columnAt(double x) =>
      (x / _columnWidth).floor().clamp(0, _columns - 1).toInt();

  double _landingRoomAt(int j) =>
      math.max(0, _shares[j] - _depths[j] - _incoming[j]);

  double _pileLimitAt(int j) => _onGround
      ? _groundPileGrowth * _shares[j] + _groundPileRoom
      : _edgePileGrowth * _shares[j] + _edgePileRoom;

  static double _eased(double remaining, double share) {
    final moving = remaining * share;
    return remaining - moving < _finished ? remaining : moving;
  }

  static void _checkFinite(double value, String name) {
    if (!value.isFinite) {
      throw ArgumentError.value(value, name, 'must be finite');
    }
  }

  static void _checkSeconds(double seconds) {
    if (!seconds.isFinite || seconds < 0) {
      throw ArgumentError.value(
        seconds,
        'seconds',
        'must be finite and not below 0',
      );
    }
  }

  double _shareOf(int j) {
    final u = (j + 0.5) / _columns;
    final x = (j + 0.5) * _columnWidth;
    switch (shape) {
      case SnowShape.flat:
        final rim = math.min(j, _columns - 1 - j);
        final rounding = rim < _rimColumns
            ? math.sqrt(1 - math.pow(1 - (rim + 0.5) / _rimColumns, 2))
            : 1.0;
        final mound = _width > _wideEdge
            ? 0.04 + 1.21 * _wave(x * _wideMoundStretch)
            : 0.5 + 0.55 * _wave(x);
        return cap * mound * rounding;
      case SnowShape.round:
        const bare = (1 - _roundHoldingShare) / 2;
        if (u < bare || u > 1 - bare) {
          return 0;
        }
        final arc = math.cos((u - 0.5) * math.pi * 0.98);
        return cap * math.pow(arc, 0.8).toDouble();
      case SnowShape.ears:
        return cap * (0.35 + 0.65 * math.sin(math.pi * u));
      case SnowShape.ground:
        return cap * (0.4 + 0.75 * _wave(x));
    }
  }

  double _wave(double x) =>
      0.5 +
      0.27 * math.sin(0.0137 * x + _phases.a) +
      0.16 * math.sin(0.037 * x + _phases.b) +
      0.05 * math.sin(0.083 * x + _phases.c);

  void _coverReference(Float32List reference) {
    if (_width <= 0) {
      return;
    }
    for (var k = 0; k < reference.length; k++) {
      if (!_referenceHolds(reference, k)) {
        reference[k] = 0;
      }
    }
  }

  bool _referenceHolds(Float32List reference, int k) =>
      _width <= 0 || (k + 0.5) / reference.length >= _visibleFrom / _width;

  static bool _differs(Float32List a, Float32List b) {
    if (a.length != b.length) {
      return true;
    }
    for (var j = 0; j < a.length; j++) {
      if (a[j] != b[j]) {
        return true;
      }
    }
    return false;
  }

  static double _sample(Float32List depths, double share) {
    final columns = depths.length;
    if (columns == 0) {
      return 0;
    }
    final p = share * columns - 0.5;
    if (p <= 0) {
      return depths[0];
    }
    if (p >= columns - 1) {
      return depths[columns - 1];
    }
    final i = p.floor();
    final t = p - i;
    return depths[i] * (1 - t) + depths[i + 1] * t;
  }

  static double _sum(Float32List depths) {
    var sum = 0.0;
    for (var j = 0; j < depths.length; j++) {
      sum += depths[j];
    }
    return sum;
  }

  bool _arrive(double share) {
    var changed = false;
    for (var j = 0; j < _columns; j++) {
      final coming = _incoming[j];
      if (coming <= 0) {
        continue;
      }
      final arriving = _eased(coming, share);
      _depths[j] += arriving;
      _incoming[j] = arriving == coming ? 0 : coming - arriving;
      changed = true;
    }
    return changed;
  }

  bool _slope() {
    final limit = _onGround ? _groundSlope : _edgeSlope;
    for (var j = 0; j < _columns; j++) {
      _scratch[j] = 0;
    }
    var moved = false;
    for (var j = 0; j + 1 < _columns; j++) {
      if (_shares[j] <= 0 || _shares[j + 1] <= 0) {
        continue;
      }
      final difference = _depths[j] - _depths[j + 1];
      final giving = _slopeShare * (difference.abs() - limit);
      if (giving < _finished) {
        continue;
      }
      final toRight = difference > 0 ? giving : -giving;
      _scratch[j] -= toRight;
      _scratch[j + 1] += toRight;
      moved = true;
    }
    if (moved) {
      for (var j = 0; j < _columns; j++) {
        _depths[j] += _scratch[j];
      }
    }
    return moved;
  }

  bool _sink(double share, double strength) {
    var changed = false;
    for (var j = 0; j < _columns; j++) {
      final limit = _sinksAbove * _shares[j] * strength;
      final excess = _depths[j] - limit;
      if (excess <= 0) {
        continue;
      }
      final old = _depths[j];
      _depths[j] = old - _eased(excess, share);
      changed = changed || _depths[j] != old;
    }
    return changed;
  }

  bool _dropFromEnds(double strength) {
    var first = 0;
    while (first < _columns && _shares[first] <= 0) {
      first++;
    }
    var last = _columns - 1;
    while (last > first && _shares[last] <= 0) {
      last--;
    }
    if (first >= _columns) {
      return false;
    }
    final droppedFirst = _dropAbove(first, strength);
    final droppedLast = last != first && _dropAbove(last, strength);
    return droppedFirst || droppedLast;
  }

  bool _dropAbove(int j, double strength) {
    final limit = _shares[j] * strength + _endRoom;
    if (_depths[j] <= limit) {
      return false;
    }
    _depths[j] = limit;
    return true;
  }

  double _take(int column, double cursorY, int reach) {
    var taken = 0.0;
    for (var k = -reach; k <= reach; k++) {
      final j = column + k;
      if (!_holds(j)) {
        continue;
      }
      final floor = _onGround
          ? math.max(0.0, edgeAt((j + 0.5) * _columnWidth) - cursorY)
          : 0.0;
      final free = _depths[j] - floor;
      if (free <= 0) {
        continue;
      }
      final old = _depths[j];
      _depths[j] = old - free * _brushGrip * (1 - k.abs() / (reach + 1));
      taken += old - _depths[j];
    }
    return taken;
  }

  double _lay(int column, int direction, double units, int pileColumns) {
    if (units <= 0) {
      return 0;
    }
    if (direction == 0) {
      return _layOneSide(column, -1, units / 2, pileColumns) +
          _layOneSide(column, 1, units / 2, pileColumns);
    }
    return _layOneSide(column, direction, units, pileColumns);
  }

  double _layOneSide(int column, int side, double units, int pileColumns) {
    var weights = 0.0;
    for (var j = 1; j <= pileColumns; j++) {
      weights += math.sin(math.pi * j / (pileColumns + 1));
    }
    var laid = 0.0;
    for (var j = 1; j <= pileColumns; j++) {
      final target = column + side * j;
      if (!_rests(target)) {
        continue;
      }
      final room = _pileLimitAt(target) - _depths[target];
      if (room <= 0) {
        continue;
      }
      final portion =
          units * math.sin(math.pi * j / (pileColumns + 1)) / weights;
      final old = _depths[target];
      _depths[target] = old + math.min(portion, room);
      laid += _depths[target] - old;
    }
    return laid;
  }

  static double _validCap(double cap) {
    if (!cap.isFinite || cap <= 0) {
      throw ArgumentError.value(cap, 'cap', 'must be finite and above 0');
    }
    return cap;
  }

  static int _defaultSeed(SnowShape shape, double cap) =>
      shape.index * 104729 + (cap * 1000).round();

  static _WavePhases _phasesFrom(math.Random random) => (
    a: random.nextDouble() * 2 * math.pi,
    b: random.nextDouble() * 2 * math.pi,
    c: random.nextDouble() * 2 * math.pi,
  );
}
