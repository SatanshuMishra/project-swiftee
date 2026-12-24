import 'dart:math' as math;

const double _longestStepSeconds = 1 / 60;
const double _leanPull = 95;
const double _leanDrag = 3.4;
const double _leanRate = 4;
const double _widestLeanDegrees = 16;
const double _strikeSpin = 55;
const double _nudgeShare = 0.5;
const double _hatPull = 260;
const double _hatDrag = 7;
const double _hatKick = 190;
const int _hitsToFall = 3;
const double _builtAfterFall = 0.05;
const double _buildPerSecond = 1 / 9;
const double _fallenBelow = 0.2;
const double _restingLean = 0.02;
const double _restingSpin = 0.02;
const double _restingHop = 0.02;
const double _restingHopSpeed = 0.2;

void _requireFinite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be finite');
  }
}

final class SnowFigure {
  const SnowFigure()
    : this._(angle: 0, spin: 0, hop: 0, hopSpeed: 0, built: 1, hits: 0);

  const SnowFigure._({
    required this.angle,
    required this.spin,
    required this.hop,
    required this.hopSpeed,
    required this.built,
    required this.hits,
  });

  final double angle;
  final double spin;
  final double hop;
  final double hopSpeed;
  final double built;
  final int hits;

  bool get fallen => built < _fallenBelow;

  bool get moving =>
      angle != 0 || spin != 0 || hop != 0 || hopSpeed != 0 || built < 1;

  SnowFigure struck(double vx) {
    _requireFinite(vx, 'vx');
    if (fallen) {
      return this;
    }
    final awayFromBall = vx < 0 ? -1.0 : 1.0;
    final collapses = hits + 1 >= _hitsToFall;
    return SnowFigure._(
      angle: angle,
      spin: spin + _strikeSpin * awayFromBall,
      hop: hop,
      hopSpeed: hopSpeed + _hatKick,
      built: collapses ? _builtAfterFall : built,
      hits: collapses ? 0 : hits + 1,
    );
  }

  SnowFigure nudged(double dx) {
    _requireFinite(dx, 'dx');
    return SnowFigure._(
      angle: angle,
      spin: spin + dx * _nudgeShare,
      hop: hop,
      hopSpeed: hopSpeed,
      built: built,
      hits: hits,
    );
  }

  SnowFigure step(double seconds) {
    if (!seconds.isFinite || seconds < 0) {
      throw ArgumentError.value(
        seconds,
        'seconds',
        'must be a finite amount of zero or more',
      );
    }
    final pieces = math.max(1, (seconds / _longestStepSeconds).ceil());
    final piece = seconds / pieces;
    var nextAngle = angle;
    var nextSpin = spin;
    var nextHop = hop;
    var nextHopSpeed = hopSpeed;
    for (var i = 0; i < pieces; i++) {
      nextSpin += (-nextAngle * _leanPull - nextSpin * _leanDrag) * piece;
      nextAngle += nextSpin * piece * _leanRate;
      if (nextAngle.abs() > _widestLeanDegrees) {
        nextAngle = nextAngle.sign * _widestLeanDegrees;
        if (nextSpin.sign == nextAngle.sign) {
          nextSpin = 0;
        }
      }
      nextHopSpeed += (-nextHop * _hatPull - nextHopSpeed * _hatDrag) * piece;
      nextHop += nextHopSpeed * piece;
      if (nextAngle.abs() < _restingLean && nextSpin.abs() < _restingSpin) {
        nextAngle = 0;
        nextSpin = 0;
      }
      if (nextHop.abs() < _restingHop &&
          nextHopSpeed.abs() < _restingHopSpeed) {
        nextHop = 0;
        nextHopSpeed = 0;
      }
    }
    return SnowFigure._(
      angle: nextAngle,
      spin: nextSpin,
      hop: nextHop,
      hopSpeed: nextHopSpeed,
      built: math.min(1, built + _buildPerSecond * seconds),
      hits: hits,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SnowFigure &&
      other.angle == angle &&
      other.spin == spin &&
      other.hop == hop &&
      other.hopSpeed == hopSpeed &&
      other.built == built &&
      other.hits == hits;

  @override
  int get hashCode => Object.hash(angle, spin, hop, hopSpeed, built, hits);

  @override
  String toString() =>
      'SnowFigure(angle: $angle, spin: $spin, hop: $hop, hopSpeed: $hopSpeed, '
      'built: $built, hits: $hits)';
}
