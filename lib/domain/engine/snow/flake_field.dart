import 'dart:math';
import 'dart:typed_data';

typedef FlakeLanding = bool Function(
  double x,
  double fromY,
  double toY,
  double amount,
);

final class FlakeField {
  FlakeField({required this._random, int natural = 150, int loose = 240})
    : _natural = _checkedCount(natural, 'natural'),
      _capacity = natural + _checkedCount(loose, 'loose'),
      _x = Float32List(natural + loose),
      _y = Float32List(natural + loose),
      _vx = Float32List(natural + loose),
      _vy = Float32List(natural + loose),
      _depth = Float32List(natural + loose),
      _radius = Float32List(natural + loose),
      _opacity = Float32List(natural + loose),
      _phase = Float32List(natural + loose),
      _turn = Float32List(natural + loose),
      _tint = Uint8List(natural + loose),
      _fade = Float32List(natural + loose),
      _spin = Float32List(natural + loose),
      _amount = Float64List(natural + loose),
      _state = Uint8List(natural + loose) {
    for (var i = 0; i < natural; i += _tintEvery) {
      _tint[i] = 1;
    }
    wanted = natural;
  }

  static const int _empty = 0;
  static const int _airborne = 1;
  static const int _fadingOut = 2;

  static const double _longestStep = 0.05;
  static const int _tintEvery = 13;
  static const double _sideMargin = 60;
  static const double _respawnNearest = 8;
  static const double _respawnSpread = 16;
  static const double _fadeInSeconds = 1;
  static const double _fadeOutSeconds = 2;
  static const double _entrySeconds = 5;
  static const double _speedLimit = 640;
  static const double _carrySideLimit = 520;
  static const double _carryUpLimit = 420;
  static const double _snowPerArea = 7.5;
  static const double _loosePiece = 17;
  static const double _looseSmallest = 0.9;
  static const double _looseLargest = 2.3;
  static const double _swirlSeconds = 2.8;
  static const double _swirlSideKick = 180;
  static const double _swirlUpKick = 260;
  static const double _swirlTurnSpeed = 300;
  static const double _gatherSpeed = 300;
  static const double _stirReach = 120;
  static const double _stirTake = 5.5;
  static const double _breeze = 13;
  static const double _sway = 9;
  static const double _bob = 8;
  static const double _baseFall = 12;
  static const double _depthFall = 34;
  static const double _looseExtraFall = 18;

  final Random _random;
  final int _natural;
  final int _capacity;
  final Float32List _x;
  final Float32List _y;
  final Float32List _vx;
  final Float32List _vy;
  final Float32List _depth;
  final Float32List _radius;
  final Float32List _opacity;
  final Float32List _phase;
  final Float32List _turn;
  final Uint8List _tint;
  final Float32List _fade;
  final Float32List _spin;
  final Float64List _amount;
  final Uint8List _state;

  late final Float32List x = _x.asUnmodifiableView();
  late final Float32List y = _y.asUnmodifiableView();
  late final Float32List vx = _vx.asUnmodifiableView();
  late final Float32List vy = _vy.asUnmodifiableView();
  late final Float32List depth = _depth.asUnmodifiableView();
  late final Float32List radius = _radius.asUnmodifiableView();
  late final Float32List opacity = _opacity.asUnmodifiableView();
  late final Float32List phase = _phase.asUnmodifiableView();
  late final Float32List turn = _turn.asUnmodifiableView();
  late final Uint8List tint = _tint.asUnmodifiableView();

  double _width = 0;
  double _height = 0;
  double _time = 0;
  double _swirl = 0;
  double _gustAt = 0;
  double _gustAge = -1;
  double _gustLength = 0;
  double _gustStrength = 0;
  bool _gustPlanned = false;
  int _wanted = 0;

  static int _checkedCount(int count, String name) {
    if (count < 0) {
      throw ArgumentError.value(count, name, 'must not be negative');
    }
    return count;
  }

  int get wanted => _wanted;

  set wanted(int value) {
    final target = value.clamp(0, _natural);
    var falling = this.falling;
    for (var i = _natural - 1; i >= 0 && falling > target; i--) {
      if (_state[i] == _airborne) {
        _state[i] = _fadingOut;
        falling--;
      }
    }
    for (var i = 0; i < _natural && falling < target; i++) {
      if (_state[i] == _fadingOut) {
        _state[i] = _airborne;
        falling++;
      }
    }
    for (var i = 0; i < _natural && falling < target; i++) {
      if (_state[i] == _empty) {
        _enterAbove(i);
        falling++;
      }
    }
    _wanted = target;
  }

  int get falling {
    var count = 0;
    for (var i = 0; i < _natural; i++) {
      if (_state[i] == _airborne) {
        count++;
      }
    }
    return count;
  }

  int get loose {
    var count = 0;
    for (var i = _natural; i < _capacity; i++) {
      if (_state[i] == _airborne) {
        count++;
      }
    }
    return count;
  }

  double get looseAmount {
    var total = 0.0;
    for (var i = _natural; i < _capacity; i++) {
      if (_state[i] == _airborne) {
        total += _amount[i];
      }
    }
    return total;
  }

  Iterable<({double x, double y})> get fallingSpots sync* {
    for (var i = 0; i < _natural; i++) {
      if (_state[i] == _airborne) {
        yield (x: _x[i], y: _y[i]);
      }
    }
  }

  void resize(double width, double height) {
    if (!width.isFinite || !height.isFinite || width < 0 || height < 0) {
      throw ArgumentError('A window of $width by $height cannot hold snow');
    }
    final hadSize = _width > 0 && _height > 0;
    final scaleX = hadSize ? width / _width : 1.0;
    final scaleY = hadSize ? height / _height : 1.0;
    for (var i = 0; i < _capacity; i++) {
      if (_state[i] == _empty) {
        continue;
      }
      if (hadSize) {
        _x[i] = _x[i] * scaleX;
        _y[i] = _y[i] * scaleY;
      } else {
        _x[i] = _spawnX(width);
      }
    }
    _width = width;
    _height = height;
  }

  void scatter() {
    for (var i = 0; i < _natural; i++) {
      if (_state[i] != _airborne) {
        continue;
      }
      _shape(i);
      _x[i] = _random.nextDouble() * _width;
      _y[i] = _random.nextDouble() * _height;
      _vx[i] = 0;
      _vy[i] = _fallSpeed(i);
      _fade[i] = 1;
      _opacity[i] = _visibility(i);
    }
  }

  void step(double seconds, {FlakeLanding? land}) {
    final dt = _clampedSeconds(seconds);
    if (dt == 0 || _width <= 0 || _height <= 0) {
      return;
    }
    _time += dt;
    _swirl *= exp(-dt / _swirlSeconds);
    final gust = _advanceGust(dt);
    final centreX = _width / 2;
    final centreY = _height / 2;
    final swirlReach = 0.35 * min(_width, _height);
    for (var i = 0; i < _capacity; i++) {
      final state = _state[i];
      if (state == _empty) {
        continue;
      }
      final isLoose = i >= _natural;
      final d = _depth[i];
      final blend = 1 - exp(-(1.25 + (1 - d) * 1.3) * dt);
      final px = _x[i];
      final py = _y[i];
      var aimX =
          _breezeAt(px) * (0.5 + d) +
          _sway * d * sin(_time * 1.3 + _phase[i]) +
          gust;
      var aimY = _fallSpeed(i) + _bob * sin(_time * 0.55 + _phase[i] * 1.7);
      if (isLoose) {
        aimY += _looseExtraFall;
      }
      if (_swirl > 0.001) {
        final fromX = px - centreX;
        final fromY = py - centreY;
        final distance = sqrt(fromX * fromX + fromY * fromY);
        if (distance > 1) {
          final pull =
              _swirlTurnSpeed * _swirl * min(1.0, distance / swirlReach);
          aimX += -fromY / distance * pull;
          aimY += fromX / distance * pull;
        }
      }
      final nextVx = _limit(_vx[i] + (aimX - _vx[i]) * blend, _speedLimit);
      final nextVy = _limit(_vy[i] + (aimY - _vy[i]) * blend, _speedLimit);
      _vx[i] = nextVx;
      _vy[i] = nextVy;
      var nx = px + nextVx * dt;
      final ny = py + nextVy * dt;
      final span = _width + 2 * _sideMargin;
      if (nx < -_sideMargin) {
        nx += span;
      } else if (nx > _width + _sideMargin) {
        nx -= span;
      }
      _x[i] = nx;
      _y[i] = ny;
      _turn[i] = _turn[i] + _spin[i] * dt;
      if (state == _fadingOut) {
        _fade[i] = _fade[i] - dt / _fadeOutSeconds;
        if (_fade[i] <= 0 || ny - _radius[i] > _height) {
          _clear(i);
          continue;
        }
      } else if (_fade[i] < 1) {
        _fade[i] = min(1.0, _fade[i] + dt / _fadeInSeconds);
      }
      _opacity[i] = _visibility(i);
      if (state != _airborne) {
        continue;
      }
      final landed = land != null && ny > py && land(nx, py, ny, _snowOf(i));
      if (landed || ny - _radius[i] > _height) {
        _finish(i);
      }
    }
  }

  void carry(double dx, double dy) {
    for (var i = 0; i < _capacity; i++) {
      if (_state[i] == _empty) {
        continue;
      }
      final share = 0.3 + 0.5 * _depth[i];
      _x[i] = _x[i] - dx * share;
      _y[i] = _y[i] - dy * share * 0.6;
      _vx[i] = _limit(_vx[i] - dx * 5.5, _carrySideLimit);
      _vy[i] = _limit(_vy[i] - dy * 4.5, _carryUpLimit);
    }
  }

  void swirl() {
    _swirl = 1;
    for (var i = 0; i < _capacity; i++) {
      if (_state[i] == _empty) {
        continue;
      }
      final side = (_random.nextDouble() * 2 - 1) * _swirlSideKick;
      final up = _random.nextDouble() * _swirlUpKick;
      _vx[i] = _limit(_vx[i] + side, _speedLimit);
      _vy[i] = _limit(_vy[i] - up, _speedLimit);
    }
  }

  void stir({
    required double x,
    required double y,
    required double vx,
    required double vy,
    required double seconds,
  }) {
    final take = _stirTake * _clampedSeconds(seconds);
    if (take == 0) {
      return;
    }
    const reachSquared = _stirReach * _stirReach;
    for (var i = 0; i < _capacity; i++) {
      if (_state[i] == _empty) {
        continue;
      }
      final dx = _x[i] - x;
      final dy = _y[i] - y;
      final distanceSquared = dx * dx + dy * dy;
      if (distanceSquared >= reachSquared) {
        continue;
      }
      final closeness = 1 - distanceSquared / reachSquared;
      final weight = take * closeness * closeness;
      _vx[i] = _limit(_vx[i] + vx * weight, _speedLimit);
      _vy[i] = _limit(_vy[i] + vy * weight, _speedLimit);
    }
  }

  double toss({
    required double x,
    required double y,
    required double vx,
    required double vy,
    required double amount,
  }) {
    if (!amount.isFinite || amount < 0) {
      throw ArgumentError.value(amount, 'amount', 'must be a finite amount');
    }
    if (amount == 0) {
      return 0;
    }
    final pieces = max(1, (amount / _loosePiece).round());
    final piece = amount / pieces;
    var placed = 0;
    for (var i = _natural; i < _capacity && placed < pieces; i++) {
      if (_state[i] != _empty) {
        continue;
      }
      _shape(i);
      _amount[i] = piece;
      _radius[i] = sqrt(piece / _snowPerArea)
          .clamp(_looseSmallest, _looseLargest);
      _x[i] = x + (_random.nextDouble() * 2 - 1) * 6;
      _y[i] = y + (_random.nextDouble() * 2 - 1) * 6;
      _vx[i] = _limit(vx + (_random.nextDouble() * 2 - 1) * 60, _speedLimit);
      _vy[i] = _limit(
        vy + (_random.nextDouble() * 2 - 1) * 60 - _random.nextDouble() * 40,
        _speedLimit,
      );
      _fade[i] = 1;
      _state[i] = _airborne;
      _opacity[i] = _visibility(i);
      placed++;
    }
    return placed == pieces ? 0 : amount - piece * placed;
  }

  double gather({
    required double x,
    required double y,
    required double reach,
    required double radius,
    required double seconds,
  }) {
    final dt = _clampedSeconds(seconds);
    final pullBlend = 1 - exp(-8 * dt);
    final reachSquared = reach * reach;
    final radiusSquared = radius * radius;
    var brought = 0.0;
    for (var i = 0; i < _capacity; i++) {
      if (_state[i] != _airborne) {
        continue;
      }
      final dx = x - _x[i];
      final dy = y - _y[i];
      final distanceSquared = dx * dx + dy * dy;
      if (distanceSquared <= radiusSquared) {
        brought += _snowOf(i);
        _finish(i);
        continue;
      }
      if (distanceSquared > reachSquared) {
        continue;
      }
      final distance = sqrt(distanceSquared);
      final towardsX = dx / distance;
      final towardsY = dy / distance;
      final speed = _gatherSpeed * (0.35 + 0.65 * (1 - distance / reach));
      final aimX = (towardsX * 0.8 - towardsY * 0.6) * speed;
      final aimY = (towardsY * 0.8 + towardsX * 0.6) * speed;
      _vx[i] = _vx[i] + (aimX - _vx[i]) * pullBlend;
      _vy[i] = _vy[i] + (aimY - _vy[i]) * pullBlend;
    }
    return brought;
  }

  static double _clampedSeconds(double seconds) {
    if (seconds.isNaN) {
      throw ArgumentError.value(seconds, 'seconds');
    }
    return seconds.clamp(0.0, _longestStep);
  }

  static double _limit(double value, double bound) =>
      value.clamp(-bound, bound);

  double _breezeAt(double px) =>
      _breeze *
      (0.62 * sin(px * 0.0047 + _time * 0.23) +
          0.38 * sin(px * 0.0019 - _time * 0.11 + 2.1));

  double _advanceGust(double dt) {
    if (!_gustPlanned) {
      _gustAt = _time + _nextGustWait();
      _gustPlanned = true;
    }
    if (_gustAge < 0 && _time >= _gustAt) {
      _gustAge = 0;
      _gustLength = 2 + _random.nextDouble() * 1.6;
      final direction = _random.nextBool() ? 1.0 : -1.0;
      _gustStrength = direction * (38 + _random.nextDouble() * 36);
    }
    if (_gustAge < 0) {
      return 0;
    }
    _gustAge += dt;
    if (_gustAge >= _gustLength) {
      _gustAge = -1;
      _gustAt = _time + _nextGustWait();
      return 0;
    }
    final ease = sin(pi * _gustAge / _gustLength);
    return _gustStrength * ease * ease;
  }

  double _nextGustWait() => 13 + _random.nextDouble() * 13;

  double _fallSpeed(int i) => _baseFall + _depthFall * _depth[i];

  double _visibility(int i) => _fade[i] * (0.55 + 0.45 * _depth[i]);

  double _snowOf(int i) =>
      i >= _natural ? _amount[i] : _radius[i] * _radius[i] * _snowPerArea;

  double _spawnX(double width) =>
      -_sideMargin + _random.nextDouble() * (width + 2 * _sideMargin);

  void _shape(int i) {
    final d = pow(_random.nextDouble(), 0.75).toDouble() * 0.72 + 0.28;
    _depth[i] = d;
    final near = d > 0.86 ? _random.nextDouble() * 1.5 : 0.0;
    _radius[i] = 0.9 + 2.5 * d * d + near;
    _phase[i] = _random.nextDouble() * 2 * pi;
    _turn[i] = _random.nextDouble() * 2 * pi;
    _spin[i] = (_random.nextDouble() * 2 - 1) * 1.4;
  }

  void _enterAbove(int i) {
    _shape(i);
    _x[i] = _spawnX(_width);
    _y[i] =
        -_respawnNearest - _random.nextDouble() * _entrySeconds * _fallSpeed(i);
    _vx[i] = 0;
    _vy[i] = _fallSpeed(i);
    _fade[i] = 0;
    _opacity[i] = 0;
    _state[i] = _airborne;
  }

  void _respawn(int i) {
    _shape(i);
    _x[i] = _spawnX(_width);
    _y[i] = -_respawnNearest - _random.nextDouble() * _respawnSpread;
    _vx[i] = 0;
    _vy[i] = _fallSpeed(i);
    _fade[i] = 0;
    _opacity[i] = 0;
  }

  void _finish(int i) {
    if (i < _natural) {
      _respawn(i);
    } else {
      _clear(i);
    }
  }

  void _clear(int i) {
    _state[i] = _empty;
    _fade[i] = 0;
    _opacity[i] = 0;
    _amount[i] = 0;
    _vx[i] = 0;
    _vy[i] = 0;
  }
}
