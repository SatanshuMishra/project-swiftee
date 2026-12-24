import 'dart:math' as math;

const double _topReach = 0.9;
const double _ballReach = 0.35;
const double _gapBetweenPiles = 3;
const double _gapToEdge = 4;
const double _stackedRise = 1.58;
const double _swayKick = 9;
const double _widestSway = 16;
const double _swayEasePerSecond = 6;
const double _restingSway = 0.02;
const double _placeTolerance = 1e-9;
const int _mostBalls = 3;

void _requireFinite(double value, String name) {
  if (!value.isFinite) {
    throw ArgumentError.value(value, name, 'must be finite');
  }
}

void _requireAmount(double value, String name) {
  if (!value.isFinite || value < 0) {
    throw ArgumentError.value(
      value,
      name,
      'must be a finite amount of zero or more',
    );
  }
}

void _requirePositive(double value, String name) {
  if (!value.isFinite || value <= 0) {
    throw ArgumentError.value(value, name, 'must be finite and above zero');
  }
}

bool _sameBalls(List<double> first, List<double> second) {
  if (first.length != second.length) {
    return false;
  }
  for (var i = 0; i < first.length; i++) {
    if (first[i] != second[i]) {
      return false;
    }
  }
  return true;
}

sealed class SnowMeeting {
  const SnowMeeting();

  const factory SnowMeeting.ground() = SnowGround;
  const factory SnowMeeting.stack(int id) = SnowStack;
  const factory SnowMeeting.hit(int id) = SnowHit;
}

final class SnowGround extends SnowMeeting {
  const SnowGround();

  @override
  bool operator ==(Object other) => other is SnowGround;

  @override
  int get hashCode => (SnowGround).hashCode;

  @override
  String toString() => 'SnowMeeting.ground()';
}

final class SnowStack extends SnowMeeting {
  const SnowStack(this.id);

  final int id;

  @override
  bool operator ==(Object other) => other is SnowStack && other.id == id;

  @override
  int get hashCode => Object.hash(SnowStack, id);

  @override
  String toString() => 'SnowMeeting.stack($id)';
}

final class SnowHit extends SnowMeeting {
  const SnowHit(this.id);

  final int id;

  @override
  bool operator ==(Object other) => other is SnowHit && other.id == id;

  @override
  int get hashCode => Object.hash(SnowHit, id);

  @override
  String toString() => 'SnowMeeting.hit($id)';
}

final class SnowPile {
  const SnowPile._({
    required this.id,
    required this.x,
    required this.balls,
    required this.hits,
    required this.sinceLanded,
    required this.leaving,
    required this.standing,
    required this.sway,
  });

  final int id;
  final double x;
  final List<double> balls;
  final int hits;
  final double sinceLanded;
  final double leaving;
  final bool standing;
  final double sway;

  double get bottom => balls.first;

  double get top => balls.last;

  double get height {
    var others = 0.0;
    for (var i = 1; i < balls.length; i++) {
      others += balls[i];
    }
    return 2 * balls.first + _stackedRise * others;
  }

  bool get snowman => balls.length > 1;

  bool get full => balls.length == _mostBalls;

  bool get _knockedDown => snowman ? hits >= SnowYard.knockedDownAt : hits >= 1;

  SnowPile _copyWith({
    double? x,
    List<double>? balls,
    int? hits,
    double? sinceLanded,
    double? leaving,
    bool? standing,
    double? sway,
  }) => SnowPile._(
    id: id,
    x: x ?? this.x,
    balls: balls ?? this.balls,
    hits: hits ?? this.hits,
    sinceLanded: sinceLanded ?? this.sinceLanded,
    leaving: leaving ?? this.leaving,
    standing: standing ?? this.standing,
    sway: sway ?? this.sway,
  );

  @override
  bool operator ==(Object other) =>
      other is SnowPile &&
      other.id == id &&
      other.x == x &&
      _sameBalls(other.balls, balls) &&
      other.hits == hits &&
      other.sinceLanded == sinceLanded &&
      other.leaving == leaving &&
      other.standing == standing &&
      other.sway == sway;

  @override
  int get hashCode => Object.hash(
    id,
    x,
    Object.hashAll(balls),
    hits,
    sinceLanded,
    leaving,
    standing,
    sway,
  );

  @override
  String toString() =>
      'SnowPile(id: $id, x: $x, balls: $balls, hits: $hits, '
      'sinceLanded: $sinceLanded, leaving: $leaving, standing: $standing, '
      'sway: $sway)';
}

List<double> _stacked(List<double> balls, double radius) {
  final sorted = [...balls, radius]..sort((a, b) => b.compareTo(a));
  final cut = <double>[sorted.first];
  for (var i = 1; i < sorted.length; i++) {
    final below = cut[i - 1];
    cut.add(
      sorted[i].clamp(
        below * SnowYard.smallestShare,
        below * SnowYard.largestShare,
      ),
    );
  }
  return List.unmodifiable(cut);
}

final class SnowYard {
  const SnowYard() : this._(piles: const [], nextId: 0);

  const SnowYard._({required this.piles, required this._nextId});

  static const int mostPiles = 5;
  static const double smallestShare = 0.55;
  static const double largestShare = 0.8;
  static const double leaveSeconds = 1.2;
  static const int knockedDownAt = 3;

  final List<SnowPile> piles;
  final int _nextId;

  SnowYard _with(List<SnowPile> next, {int? nextId}) =>
      SnowYard._(piles: List.unmodifiable(next), nextId: nextId ?? _nextId);

  SnowMeeting meeting(double x, double radius, {double drawnAt = 1}) {
    _requireFinite(x, 'x');
    _requirePositive(radius, 'radius');
    _requireAmount(drawnAt, 'drawnAt');
    if (drawnAt == 0) {
      return const SnowMeeting.ground();
    }
    SnowPile? nearest;
    var nearestDistance = double.infinity;
    for (final pile in piles) {
      if (!pile.standing) {
        continue;
      }
      final distance = (x - pile.x).abs();
      final reach = pile.top * drawnAt * _topReach + radius * _ballReach;
      if (distance <= reach && distance < nearestDistance) {
        nearest = pile;
        nearestDistance = distance;
      }
    }
    if (nearest == null) {
      return const SnowMeeting.ground();
    }
    return nearest.full
        ? SnowMeeting.hit(nearest.id)
        : SnowMeeting.stack(nearest.id);
  }

  SnowYard landed({
    required double x,
    required double radius,
    required double width,
    double drawnAt = 1,
  }) {
    _requireFinite(x, 'x');
    _requirePositive(radius, 'radius');
    _requirePositive(width, 'width');
    final met = meeting(x, radius, drawnAt: drawnAt);
    switch (met) {
      case SnowStack(:final id):
        return _with([
          for (final pile in piles)
            pile.id == id
                ? pile._copyWith(
                    balls: _stacked(pile.balls, radius),
                    sinceLanded: 0,
                  )
                : pile,
        ]);
      case SnowGround():
      case SnowHit():
        return _withNewPile(x, radius, width);
    }
  }

  SnowYard _withNewPile(double x, double radius, double width) {
    final pile = SnowPile._(
      id: _nextId,
      x: _clearPlace(x, radius, width),
      balls: List.unmodifiable([radius]),
      hits: 0,
      sinceLanded: 0,
      leaving: 0,
      standing: true,
      sway: 0,
    );
    final next = [...piles, pile];
    final standingCount = next.where((each) => each.standing).length;
    if (standingCount <= mostPiles) {
      return _with(next, nextId: _nextId + 1);
    }
    final oldest = next.indexWhere((each) => each.standing);
    next[oldest] = next[oldest]._copyWith(standing: false, leaving: 0);
    return _with(next, nextId: _nextId + 1);
  }

  double _clearPlace(double x, double radius, double width) {
    final lowest = radius + _gapToEdge;
    final highest = width - radius - _gapToEdge;
    if (lowest > highest) {
      return width / 2;
    }
    final wanted = x.clamp(lowest, highest);
    final standing = piles.where((pile) => pile.standing).toList();
    bool clear(double place) =>
        place >= lowest - _placeTolerance &&
        place <= highest + _placeTolerance &&
        standing.every(
          (pile) =>
              (place - pile.x).abs() >=
              pile.bottom + radius + _gapBetweenPiles - _placeTolerance,
        );
    final candidates = <double>[
      wanted,
      for (final pile in standing) ...[
        pile.x - pile.bottom - radius - _gapBetweenPiles,
        pile.x + pile.bottom + radius + _gapBetweenPiles,
      ],
    ].where(clear).toList();
    if (candidates.isEmpty) {
      return wanted;
    }
    candidates.sort((a, b) {
      final byDistance = (a - wanted).abs().compareTo((b - wanted).abs());
      return byDistance != 0 ? byDistance : a.compareTo(b);
    });
    return candidates.first;
  }

  SnowYard struck(int id, double vx) {
    _requireFinite(vx, 'vx');
    final index = piles.indexWhere((pile) => pile.id == id);
    if (index < 0) {
      throw ArgumentError.value(id, 'id', 'names no pile in the yard');
    }
    final pile = piles[index];
    if (!pile.standing) {
      return this;
    }
    final awayFromBall = vx < 0 ? -1.0 : 1.0;
    final hit = pile._copyWith(
      hits: pile.hits + 1,
      sway: (pile.sway + _swayKick * awayFromBall).clamp(
        -_widestSway,
        _widestSway,
      ),
    );
    final next = [...piles];
    next[index] = hit._knockedDown
        ? hit._copyWith(standing: false, leaving: 0)
        : hit;
    return _with(next);
  }

  (SnowYard, double?) pickedUp(int id) {
    final index = piles.indexWhere(
      (pile) => pile.id == id && pile.standing && !pile.snowman,
    );
    if (index < 0) {
      return (this, null);
    }
    final radius = piles[index].bottom;
    return (_with([...piles]..removeAt(index)), radius);
  }

  SnowYard step(double seconds) {
    _requireAmount(seconds, 'seconds');
    final ease = math.exp(-_swayEasePerSecond * seconds);
    final next = <SnowPile>[];
    for (final pile in piles) {
      final leaving = pile.standing ? 0.0 : pile.leaving + seconds;
      if (!pile.standing && leaving >= leaveSeconds) {
        continue;
      }
      final eased = pile.sway * ease;
      next.add(
        pile._copyWith(
          sinceLanded: pile.sinceLanded + seconds,
          leaving: leaving,
          sway: eased.abs() < _restingSway ? 0 : eased,
        ),
      );
    }
    return _with(next);
  }

  SnowYard resized(double from, double to) {
    _requirePositive(from, 'from');
    _requirePositive(to, 'to');
    return _with([
      for (final pile in piles)
        pile._copyWith(x: _insideWidth(pile.x * to / from, pile.bottom, to)),
    ]);
  }

  double _insideWidth(double x, double radius, double width) {
    final lowest = radius + _gapToEdge;
    final highest = width - radius - _gapToEdge;
    if (lowest > highest) {
      return width / 2;
    }
    return x.clamp(lowest, highest);
  }

  @override
  bool operator ==(Object other) {
    if (other is! SnowYard ||
        other._nextId != _nextId ||
        other.piles.length != piles.length) {
      return false;
    }
    for (var i = 0; i < piles.length; i++) {
      if (other.piles[i] != piles[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(_nextId, Object.hashAll(piles));

  @override
  String toString() => 'SnowYard(piles: $piles)';
}
