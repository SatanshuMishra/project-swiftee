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

typedef _Pile = ({
  double laid,
  double offLeft,
  double offRight,
  int peakColumn,
});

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
  static const double _slumpsPerSecond = 30;
  static const double _slumpShare = 0.24;
  static const double _slumpStep = 1.5;
  static const double _groundSlumpStep = 0.9;
  static const double _spillPerSecond = 0.5;
  static const double _sinkPerSecond = 0.25;
  static const double _groundSinkPerSecond = 0.5;
  static const double _sweptStaysOpen = 1;
  static const double _settledAfter = 0.5;
  static const double _brushStep = 3;
  static const double _brushDepthUnderEdge = 9;
  static const int _brushReach = 7;
  static const int _narrowBrushReach = 4;
  static const double _stillSpeed = 150;
  static const double _throwingSpeed = 1400;
  static const double _mostThrown = 0.6;
  static const double _straightUpOrDown = 0.2;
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
  Float32List _depths = Float32List(0);
  Float32List _shares = Float32List(0);
  Float32List _openFor = Float32List(0);
  Float32List _scratch = Float32List(0);
  Float32List? _reference;
  double _heldFor = 0;
  double _slumpClock = 0;

  double get width => _width;

  double get amount {
    var sum = 0.0;
    for (var j = 0; j < _columns; j++) {
      sum += _depths[j];
    }
    return sum * _columnWidth;
  }

  double get _columnWidth => _columns == 0 ? 0 : _width / _columns;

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
    final columns = width > 0 ? (width / _pixelsPerColumn).ceil() : 0;
    _width = width;
    _visibleFrom = visibleFrom;
    _columns = columns;
    _depths = Float32List(columns);
    _shares = Float32List(columns);
    _openFor = Float32List(columns);
    _scratch = Float32List(columns);
    _heldFor = 0;
    _coverReference(reference);
    _reference = reference;
    for (var j = 0; j < columns; j++) {
      if (_visible(j)) {
        _shares[j] = _shareOf(j);
        _depths[j] = _sample(reference, (j + 0.5) / columns);
      }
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
    for (var j = 0; j < _columns; j++) {
      _depths[j] = _shares[j] * share;
    }
    _reference = null;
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
    final share = x / _width;
    final depthUnits = amount / _columnWidth;
    final landed = _spread(_depths, share, depthUnits, _visible);
    final reference = _reference;
    if (landed && reference != null) {
      _spread(
        reference,
        share,
        depthUnits,
        (k) => _referenceHolds(reference, k),
      );
    }
  }

  void settle(double seconds, {double strength = 1}) {
    if (!seconds.isFinite || seconds < 0) {
      throw ArgumentError.value(
        seconds,
        'seconds',
        'must be finite and not below 0',
      );
    }
    if (!strength.isFinite || strength < 0) {
      throw ArgumentError.value(
        strength,
        'strength',
        'must be finite and not below 0',
      );
    }
    if (_columns == 0) {
      return;
    }
    _heldFor += seconds;
    if (_heldFor >= _settledAfter) {
      _reference = null;
    }
    _slumpClock += seconds;
    final slumps = (_slumpClock * _slumpsPerSecond).floor();
    _slumpClock -= slumps / _slumpsPerSecond;
    for (var i = 0; i < slumps; i++) {
      _slump();
    }
    _spill(1 - math.pow(1 - _spillPerSecond, seconds).toDouble(), strength);
    final sinkRate = shape == SnowShape.ground
        ? _groundSinkPerSecond
        : _sinkPerSecond;
    _sink(1 - math.pow(1 - sinkRate, seconds).toDouble(), strength);
    for (var j = 0; j < _columns; j++) {
      _openFor[j] = math.max(0, _openFor[j] - seconds);
    }
  }

  List<LooseSnow> brush({
    required double fromX,
    required double fromY,
    required double toX,
    required double toY,
    required double seconds,
  }) {
    for (final (value, name) in [
      (fromX, 'fromX'),
      (fromY, 'fromY'),
      (toX, 'toX'),
      (toY, 'toY'),
    ]) {
      if (!value.isFinite) {
        throw ArgumentError.value(value, name, 'must be finite');
      }
    }
    if (!seconds.isFinite || seconds < 0) {
      throw ArgumentError.value(
        seconds,
        'seconds',
        'must be finite and not below 0',
      );
    }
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
    final reach = _width < _wideEdge ? _narrowBrushReach : _brushReach;
    final steps = math.max(1, (distance / _brushStep).ceil());
    final columnWidth = _columnWidth;
    final loose = <LooseSnow>[];
    var pending = 0.0;
    var lastPile = -1;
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
      _sweep(column);
      if (taken <= 0 && pending == 0) {
        continue;
      }
      final carried = pending + taken;
      final thrown = carried * thrownShare;
      final piled = carried - thrown;
      final pile = _lay(column, direction, piled, reach);
      pending = piled - pile.laid - pile.offLeft - pile.offRight;
      lastPile = pile.peakColumn;
      if (thrown > 0) {
        loose.add(LooseSnow(x: px, y: surface, amount: thrown * columnWidth));
      }
      if (pile.offLeft > 0) {
        loose.add(_looseAt(_leftEnd, pile.offLeft * columnWidth));
      }
      if (pile.offRight > 0) {
        loose.add(_looseAt(_width, pile.offRight * columnWidth));
      }
    }
    if (lastPile >= 0) {
      _depths[lastPile] += pending;
      _reference = null;
    }
    return List.unmodifiable(loose);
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
    for (var j = 0; j < _columns; j++) {
      _depths[j] = _scratch[j];
    }
    _reference = null;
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
    return List.unmodifiable(loose);
  }

  double get _leftEnd => math.max(0, _visibleFrom);

  LooseSnow _looseAt(double x, double amount) =>
      LooseSnow(x: x, y: edgeAt(x) - depthAt(x), amount: amount);

  bool _visible(int j) => (j + 0.5) * _columnWidth >= _visibleFrom;

  bool _holds(int j) => j >= 0 && j < _columns && _visible(j);

  int _columnAt(double x) =>
      (x / _columnWidth).floor().clamp(0, _columns - 1).toInt();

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

  bool _spread(
    Float32List into,
    double share,
    double depthUnits,
    bool Function(int) holds,
  ) {
    final columns = into.length;
    if (columns == 0) {
      return false;
    }
    final centre = (share * columns).floor().clamp(0, columns - 1).toInt();
    var weights = 0.0;
    for (var k = -3; k <= 3; k++) {
      final j = centre + k;
      if (j >= 0 && j < columns && holds(j)) {
        weights += 4 - k.abs();
      }
    }
    if (weights == 0) {
      return false;
    }
    for (var k = -3; k <= 3; k++) {
      final j = centre + k;
      if (j >= 0 && j < columns && holds(j)) {
        into[j] += depthUnits * (4 - k.abs()) / weights;
      }
    }
    return true;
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

  void _slump() {
    final step = shape == SnowShape.ground ? _groundSlumpStep : _slumpStep;
    for (var j = 0; j < _columns; j++) {
      _scratch[j] = 0;
    }
    for (var j = 0; j + 1 < _columns; j++) {
      if (_shares[j] <= 0 || _shares[j + 1] <= 0) {
        continue;
      }
      final difference = _depths[j] - _depths[j + 1];
      if (difference > step && _openFor[j + 1] <= 0) {
        final moved = _slumpShare * (difference - step);
        _scratch[j] -= moved;
        _scratch[j + 1] += moved;
      } else if (difference < -step && _openFor[j] <= 0) {
        final moved = _slumpShare * (-difference - step);
        _scratch[j] += moved;
        _scratch[j + 1] -= moved;
      }
    }
    for (var j = 0; j < _columns; j++) {
      _depths[j] += _scratch[j];
    }
  }

  double _roomAt(int j, double strength) {
    if (j < 0 || j >= _columns || _shares[j] <= 0 || _openFor[j] > 0) {
      return 0;
    }
    return math.max(0, _shares[j] * strength - _depths[j]);
  }

  void _spill(double share, double strength) {
    if (share <= 0) {
      return;
    }
    var room = 0.0;
    for (var j = 0; j < _columns; j++) {
      room += _roomAt(j, strength);
    }
    for (var i = 0; i < _columns && room > 0; i++) {
      final excess = _depths[i] - _shares[i] * strength;
      if (excess <= 0) {
        continue;
      }
      var moving = excess * share;
      for (var k = 1; moving > 0 && (i - k >= 0 || i + k < _columns); k++) {
        final left = _roomAt(i - k, strength);
        final right = _roomAt(i + k, strength);
        if (left <= 0 && right <= 0) {
          continue;
        }
        var toLeft = math.min(left, moving / 2);
        final toRight = math.min(right, moving - toLeft);
        toLeft = math.min(left, moving - toRight);
        if (toLeft > 0) {
          _depths[i - k] += toLeft;
        }
        if (toRight > 0) {
          _depths[i + k] += toRight;
        }
        _depths[i] -= toLeft + toRight;
        moving -= toLeft + toRight;
        room -= toLeft + toRight;
      }
    }
  }

  void _sink(double share, double strength) {
    if (share <= 0) {
      return;
    }
    var total = 0.0;
    var holds = 0.0;
    var excess = 0.0;
    for (var j = 0; j < _columns; j++) {
      final limit = _shares[j] * strength;
      total += _depths[j];
      holds += limit;
      excess += math.max(0, _depths[j] - limit);
    }
    final surplus = total - holds;
    if (surplus <= 0 || excess <= 0) {
      return;
    }
    final sinking = surplus * share / excess;
    for (var j = 0; j < _columns; j++) {
      final over = _depths[j] - _shares[j] * strength;
      if (over > 0) {
        _depths[j] -= over * sinking;
      }
    }
  }

  double _take(int column, double cursorY, int reach) {
    var taken = 0.0;
    for (var k = -reach; k <= reach; k++) {
      final j = column + k;
      if (!_holds(j)) {
        continue;
      }
      final below = math.max(0, edgeAt((j + 0.5) * _columnWidth) - cursorY);
      final above = _depths[j] - below;
      if (above <= 0) {
        continue;
      }
      final old = _depths[j];
      _depths[j] = old - above * (1 - k.abs() / (reach + 1));
      taken += old - _depths[j];
    }
    return taken;
  }

  void _sweep(int column) {
    for (var j = column - 1; j <= column + 1; j++) {
      if (_holds(j)) {
        _openFor[j] = _sweptStaysOpen;
      }
    }
  }

  _Pile _lay(int column, int direction, double units, int reach) {
    if (units <= 0) {
      return (laid: 0, offLeft: 0, offRight: 0, peakColumn: column);
    }
    final sides = direction == 0 ? const [-1, 1] : [direction];
    final perSide = units / sides.length;
    var laid = 0.0;
    var offLeft = 0.0;
    var offRight = 0.0;
    var peakColumn = column;
    var peakWeight = -1.0;
    for (final side in sides) {
      var weights = 0.0;
      var holdingWeights = 0.0;
      for (var j = 1; j <= reach; j++) {
        final weight = math.sin(math.pi * j / (reach + 1));
        weights += weight;
        if (_holds(column + side * j)) {
          holdingWeights += weight;
        }
      }
      final stays = shape == SnowShape.ground;
      if (stays && holdingWeights == 0) {
        final old = _depths[column];
        _depths[column] = old + perSide;
        laid += _depths[column] - old;
        continue;
      }
      for (var j = 1; j <= reach; j++) {
        final target = column + side * j;
        final weight = math.sin(math.pi * j / (reach + 1));
        if (_holds(target)) {
          final portion = perSide * weight / (stays ? holdingWeights : weights);
          final old = _depths[target];
          _depths[target] = old + portion;
          laid += _depths[target] - old;
          if (weight > peakWeight) {
            peakWeight = weight;
            peakColumn = target;
          }
        } else if (!stays) {
          final portion = perSide * weight / weights;
          if (side < 0) {
            offLeft += portion;
          } else {
            offRight += portion;
          }
        }
      }
    }
    return (
      laid: laid,
      offLeft: offLeft,
      offRight: offRight,
      peakColumn: peakColumn,
    );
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
