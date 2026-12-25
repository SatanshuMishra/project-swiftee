import 'dart:math' as math;

const double _timeTolerance = 1e-9;
const double _areaTolerance = 1e-6;

const double _throwShare = 0.75;
const double _slowestThrow = 160;
const double _slowestFlick = 320;
const double _fastestAcross = 1100;
const double _fastestUpOrDown = 1000;
const double _dropShare = 0.2;
const double _fastestDropAcross = 90;

const double _throwGravity = 950;
const double _dropGravity = 1500;
const double _longestStepSeconds = 1 / 120;
const double _aimConeRadians = 20 * math.pi / 180;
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
  const SnowballGrip()
    : this._(area: math.pi * smallest * smallest, heldFor: 0, pickedUp: false);

  const SnowballGrip.pickedUp(double radius)
    : this._(area: math.pi * radius * radius, heldFor: 0, pickedUp: true);

  const SnowballGrip._({
    required this.area,
    required this.heldFor,
    required this._pickedUp,
  });

  static const double smallest = 8;
  static const double largest = 34;
  static const double skyRate = 900;
  static const double quickTap = 0.18;

  static const double _largestArea = math.pi * largest * largest;

  final double area;
  final double heldFor;
  final bool _pickedUp;

  double get radius => math.sqrt(area / math.pi);

  bool get full => area >= _largestArea - _areaTolerance;

  bool get makesBall => _pickedUp || heldFor + _timeTolerance >= quickTap;

  SnowballGrip hold(
    double seconds, {
    double scooped = 0,
    double strength = 1,
    bool rolling = false,
  }) {
    _requireAmount(seconds, 'seconds');
    _requireAmount(scooped, 'scooped');
    _requireAmount(strength, 'strength');
    _requireAmount(area, 'area');
    final fromSky = rolling ? 0.0 : skyRate * strength * seconds;
    return SnowballGrip._(
      area: math.min(_largestArea, area + fromSky + scooped),
      heldFor: heldFor + seconds,
      pickedUp: _pickedUp,
    );
  }

  Snowball? release({
    required double x,
    required double y,
    required double vx,
    required double vy,
    required double peak,
    List<SnowTarget> targets = const [],
  }) {
    _requireFinite(x, 'x');
    _requireFinite(y, 'y');
    _requireFinite(vx, 'vx');
    _requireFinite(vy, 'vy');
    _requireAmount(peak, 'peak');
    _requireAmount(area, 'area');
    if (!makesBall) {
      return null;
    }
    final flicked =
        peak >= _slowestFlick && math.sqrt(vx * vx + vy * vy) >= _slowestThrow;
    if (!flicked) {
      return Snowball(
        x: x,
        y: y,
        vx: (vx * _dropShare).clamp(-_fastestDropAcross, _fastestDropAcross),
        vy: math.max(0, vy * _dropShare),
        radius: radius,
        thrown: false,
      );
    }
    final (throwX, throwY) = _thrownVelocity(vx, vy);
    final (aimedX, aimedY) =
        _aimedVelocity(x, y, throwX, throwY, targets) ?? (throwX, throwY);
    return Snowball(
      x: x,
      y: y,
      vx: aimedX,
      vy: aimedY,
      radius: radius,
      thrown: true,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SnowballGrip &&
      other.area == area &&
      other.heldFor == heldFor &&
      other._pickedUp == _pickedUp;

  @override
  int get hashCode => Object.hash(area, heldFor, _pickedUp);

  @override
  String toString() =>
      'SnowballGrip(area: $area, heldFor: $heldFor, pickedUp: $_pickedUp)';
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
      _throwGravity *
          (_throwGravity * distance * distance + 2 * rise * speedSquared);
  if (reach < 0) {
    return null;
  }
  final elevation = math.atan(
    (speedSquared - math.sqrt(reach)) / (_throwGravity * distance),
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
    this.thrown = true,
  });

  final double x;
  final double y;
  final double vx;
  final double vy;
  final double radius;
  final bool thrown;

  Snowball step(double seconds) {
    _requireAmount(seconds, 'seconds');
    final gravity = thrown ? _throwGravity : _dropGravity;
    final pieces = math.max(1, (seconds / _longestStepSeconds).ceil());
    final piece = seconds / pieces;
    var nextX = x;
    var nextY = y;
    var nextVy = vy;
    for (var i = 0; i < pieces; i++) {
      nextX += vx * piece;
      nextY += nextVy * piece + 0.5 * gravity * piece * piece;
      nextVy += gravity * piece;
    }
    return Snowball(
      x: nextX,
      y: nextY,
      vx: vx,
      vy: nextVy,
      radius: radius,
      thrown: thrown,
    );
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
      other.radius == radius &&
      other.thrown == thrown;

  @override
  int get hashCode => Object.hash(x, y, vx, vy, radius, thrown);

  @override
  String toString() =>
      'Snowball(x: $x, y: $y, vx: $vx, vy: $vy, radius: $radius, '
      'thrown: $thrown)';
}
