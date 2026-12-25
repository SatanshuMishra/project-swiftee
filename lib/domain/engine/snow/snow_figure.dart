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
  const SnowFigure() : this._(stood: 0);

  const SnowFigure.standing() : this._(stood: _completeAt);

  const SnowFigure._({
    required this.stood,
    this.angle = 0,
    this.spin = 0,
    this.hop = 0,
    this.hopSpeed = 0,
    this.hits = 0,
    this._fallenFor = 0,
  });

  static const double riseSeconds = 0.95;
  static const double firstPieceAfter = 0.12;
  static const double pieceEvery = 0.09;
  static const double pieceSeconds = 0.26;
  static const double lastPieceSeconds = 0.44;
  static const double returnsAfter = 7;
  static const int pieces = 4;

  static const double _completeAt =
      riseSeconds +
      firstPieceAfter +
      (pieces - 1) * pieceEvery +
      lastPieceSeconds;

  final double stood;
  final double angle;
  final double spin;
  final double hop;
  final double hopSpeed;
  final int hits;
  final double _fallenFor;

  bool get fallen => hits >= _hitsToFall;

  double get risen => (stood / riseSeconds).clamp(0.0, 1.0);

  double pieceShown(int index) {
    if (index < 0 || index >= pieces) {
      throw RangeError.range(index, 0, pieces - 1, 'index');
    }
    final starts = riseSeconds + firstPieceAfter + index * pieceEvery;
    final lasts = index == pieces - 1 ? lastPieceSeconds : pieceSeconds;
    if (stood >= starts + lasts) {
      return 1;
    }
    return ((stood - starts) / lasts).clamp(0.0, 1.0);
  }

  bool get complete => !fallen && stood >= _completeAt;

  bool get moving =>
      angle != 0 || spin != 0 || hop != 0 || hopSpeed != 0 || !complete;

  SnowFigure struck(double vx) {
    _requireFinite(vx, 'vx');
    if (fallen) {
      return this;
    }
    final awayFromBall = vx < 0 ? -1.0 : 1.0;
    return SnowFigure._(
      stood: stood,
      angle: angle,
      spin: spin + _strikeSpin * awayFromBall,
      hop: hop,
      hopSpeed: hopSpeed + _hatKick,
      hits: hits + 1,
    );
  }

  SnowFigure nudged(double dx) {
    _requireFinite(dx, 'dx');
    return SnowFigure._(
      stood: stood,
      angle: angle,
      spin: spin + dx * _nudgeShare,
      hop: hop,
      hopSpeed: hopSpeed,
      hits: hits,
      fallenFor: _fallenFor,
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
    if (fallen) {
      final down = _fallenFor + seconds;
      if (down >= returnsAfter) {
        return SnowFigure._(
          stood: 0,
          angle: nextAngle,
          spin: nextSpin,
          hop: nextHop,
          hopSpeed: nextHopSpeed,
        );
      }
      return SnowFigure._(
        stood: stood,
        angle: nextAngle,
        spin: nextSpin,
        hop: nextHop,
        hopSpeed: nextHopSpeed,
        hits: hits,
        fallenFor: down,
      );
    }
    return SnowFigure._(
      stood: math.min(_completeAt, stood + seconds),
      angle: nextAngle,
      spin: nextSpin,
      hop: nextHop,
      hopSpeed: nextHopSpeed,
      hits: hits,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SnowFigure &&
      other.stood == stood &&
      other.angle == angle &&
      other.spin == spin &&
      other.hop == hop &&
      other.hopSpeed == hopSpeed &&
      other.hits == hits &&
      other._fallenFor == _fallenFor;

  @override
  int get hashCode =>
      Object.hash(stood, angle, spin, hop, hopSpeed, hits, _fallenFor);

  @override
  String toString() =>
      'SnowFigure(stood: $stood, angle: $angle, spin: $spin, hop: $hop, '
      'hopSpeed: $hopSpeed, hits: $hits)';
}
