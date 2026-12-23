import 'dart:math' as math;

const double _gatherStartSeconds = 0.16;
const double _fullAtSeconds = 0.55;
const double _massPerSecond = 60;
const double _massPerScoop = 0.5;
const double _fullMass =
    _massPerSecond * (_fullAtSeconds - _gatherStartSeconds);
const double _baseRadius = 5;
const double _radiusPerRootMass = 1.7;
const double _timeTolerance = 1e-9;
const double _massTolerance = 1e-6;

const double _throwShare = 0.75;
const double _slowestRelease = 160;
const double _fastestAcross = 1100;
const double _fastestUpOrDown = 1000;

const double _gravity = 950;
const double _longestStepSeconds = 1 / 120;
const double _aimConeRadians = 12 * math.pi / 180;
const double _levelTolerance = 1e-9;

void _requireAmount(double value, String name) {
  if (!value.isFinite || value < 0) {
    throw ArgumentError.value(
      value,
      name,
      'must be a finite amount of zero or more',
    );
  }
}

void _requireFinite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be finite');
  }
}

final class SnowTarget {
  const SnowTarget({
    required this.id,
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  }) : assert(width >= 0),
       assert(height >= 0);

  final String id;
  final double left;
  final double top;
  final double width;
  final double height;

  double get right => left + width;
  double get bottom => top + height;
  double get middleX => left + width / 2;
  double get middleY => top + height / 2;

  @override
  bool operator ==(Object other) =>
      other is SnowTarget &&
      other.id == id &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(id, left, top, width, height);

  @override
  String toString() =>
      'SnowTarget(id: $id, left: $left, top: $top, width: $width, height: $height)';
}

final class SnowballGrip {
  const SnowballGrip() : this._(heldSeconds: 0, scooped: 0);

  const SnowballGrip._({required this.heldSeconds, required this.scooped});

  final double heldSeconds;
  final double scooped;

  SnowballGrip hold(double seconds, {double scooped = 0}) {
    _requireAmount(seconds, 'seconds');
    _requireAmount(scooped, 'scooped');
    return SnowballGrip._(
      heldSeconds: heldSeconds + seconds,
      scooped: this.scooped + scooped,
    );
  }

  bool get gathering => heldSeconds + _timeTolerance >= _gatherStartSeconds;

  double get mass {
    if (!gathering) {
      return 0;
    }
    final grown =
        _massPerSecond * math.max(0, heldSeconds - _gatherStartSeconds) +
        _massPerScoop * scooped;
    return math.min(_fullMass, grown);
  }

  bool get full => mass >= _fullMass - _massTolerance;

  double get radius => _baseRadius + _radiusPerRootMass * math.sqrt(mass);

  Snowball? release({
    required double x,
    required double y,
    required double vx,
    required double vy,
    List<SnowTarget> targets = const [],
  }) {
    _requireFinite(x, 'x');
    _requireFinite(y, 'y');
    _requireFinite(vx, 'vx');
    _requireFinite(vy, 'vy');
    if (!gathering || math.sqrt(vx * vx + vy * vy) < _slowestRelease) {
      return null;
    }
    final (throwX, throwY) = _thrownVelocity(vx, vy);
    final (aimedX, aimedY) =
        _aimedVelocity(x, y, throwX, throwY, targets) ?? (throwX, throwY);
    return Snowball(x: x, y: y, vx: aimedX, vy: aimedY, radius: radius);
  }

  @override
  bool operator ==(Object other) =>
      other is SnowballGrip &&
      other.heldSeconds == heldSeconds &&
      other.scooped == scooped;

  @override
  int get hashCode => Object.hash(heldSeconds, scooped);

  @override
  String toString() =>
      'SnowballGrip(heldSeconds: $heldSeconds, scooped: $scooped)';
}

(double, double) _thrownVelocity(double cursorX, double cursorY) {
  final x = cursorX * _throwShare;
  final y = cursorY * _throwShare;
  final scale = math.min(
    1.0,
    math.min(
      x == 0 ? double.infinity : _fastestAcross / x.abs(),
      y == 0 ? double.infinity : _fastestUpOrDown / y.abs(),
    ),
  );
  return (x * scale, y * scale);
}

(double, double)? _aimedVelocity(
  double x,
  double y,
  double vx,
  double vy,
  List<SnowTarget> targets,
) {
  SnowTarget? nearest;
  var nearestAngle = double.infinity;
  for (final target in targets) {
    final toX = target.middleX - x;
    final toY = target.middleY - y;
    if (toX == 0 && toY == 0) {
      continue;
    }
    final angle = math.atan2(vx * toY - vy * toX, vx * toX + vy * toY).abs();
    if (angle <= _aimConeRadians && angle < nearestAngle) {
      nearest = target;
      nearestAngle = angle;
    }
  }
  if (nearest == null) {
    return null;
  }
  return _lowerArc(nearest.middleX - x, y - nearest.middleY, vx, vy);
}

(double, double)? _lowerArc(double across, double rise, double vx, double vy) {
  final distance = across.abs();
  if (distance < _levelTolerance) {
    return null;
  }
  final speedSquared = vx * vx + vy * vy;
  final reach =
      speedSquared * speedSquared -
      _gravity * (_gravity * distance * distance + 2 * rise * speedSquared);
  if (reach < 0) {
    return null;
  }
  final elevation = math.atan(
    (speedSquared - math.sqrt(reach)) / (_gravity * distance),
  );
  final speed = math.sqrt(speedSquared);
  return (
    across.sign * speed * math.cos(elevation),
    -speed * math.sin(elevation),
  );
}

final class Snowball {
  const Snowball({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
  });

  final double x;
  final double y;
  final double vx;
  final double vy;
  final double radius;

  Snowball step(double seconds) {
    _requireAmount(seconds, 'seconds');
    final pieces = math.max(1, (seconds / _longestStepSeconds).ceil());
    final piece = seconds / pieces;
    var nextX = x;
    var nextY = y;
    var nextVy = vy;
    for (var i = 0; i < pieces; i++) {
      nextX += vx * piece;
      nextY += nextVy * piece + 0.5 * _gravity * piece * piece;
      nextVy += _gravity * piece;
    }
    return Snowball(x: nextX, y: nextY, vx: vx, vy: nextVy, radius: radius);
  }

  bool hits(SnowTarget target) {
    final nearestX = x.clamp(target.left, target.right);
    final nearestY = y.clamp(target.top, target.bottom);
    final dx = x - nearestX;
    final dy = y - nearestY;
    return dx * dx + dy * dy <= radius * radius;
  }

  @override
  bool operator ==(Object other) =>
      other is Snowball &&
      other.x == x &&
      other.y == y &&
      other.vx == vx &&
      other.vy == vy &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(x, y, vx, vy, radius);

  @override
  String toString() =>
      'Snowball(x: $x, y: $y, vx: $vx, vy: $vy, radius: $radius)';
}
