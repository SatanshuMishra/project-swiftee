import 'dart:typed_data';

enum SnowQuality { full, thin, still }

const int _framesPerGroup = 90;
const int _middleOfGroup = _framesPerGroup ~/ 2;
const int _slowGroupsToGiveWay = 3;
const int _fullLimitMicroseconds = 4000;
const int _thinLimitMicroseconds = 6000;

final class SnowPace {
  SnowPace();

  final Int64List _group = Int64List(_framesPerGroup);
  final Int64List _ordered = Int64List(_framesPerGroup);
  int _filled = 0;
  int _slowGroups = 0;
  SnowQuality _quality = SnowQuality.full;

  SnowQuality get quality => _quality;

  double get share => switch (_quality) {
    SnowQuality.full => 1,
    SnowQuality.thin => 0.5,
    SnowQuality.still => 0,
  };

  Duration interval({required bool playing}) => switch (_quality) {
    SnowQuality.full => Duration(milliseconds: playing ? 16 : 33),
    SnowQuality.thin => Duration(milliseconds: playing ? 33 : 50),
    SnowQuality.still => throw StateError(
      'still snow is a picture and is not redrawn',
    ),
  };

  void frame(Duration cost) {
    if (cost.isNegative) {
      throw ArgumentError.value(cost, 'cost', 'must not be negative');
    }
    final limit = switch (_quality) {
      SnowQuality.full => _fullLimitMicroseconds,
      SnowQuality.thin => _thinLimitMicroseconds,
      SnowQuality.still => null,
    };
    if (limit == null) {
      return;
    }
    _group[_filled] = cost.inMicroseconds;
    _filled++;
    if (_filled < _framesPerGroup) {
      return;
    }
    _filled = 0;
    _slowGroups = _middleCost() > limit ? _slowGroups + 1 : 0;
    if (_slowGroups < _slowGroupsToGiveWay) {
      return;
    }
    _slowGroups = 0;
    _quality = switch (_quality) {
      SnowQuality.full => SnowQuality.thin,
      SnowQuality.thin => SnowQuality.still,
      SnowQuality.still => SnowQuality.still,
    };
  }

  int _middleCost() {
    _ordered.setRange(0, _framesPerGroup, _group);
    for (var next = 1; next < _framesPerGroup; next++) {
      final value = _ordered[next];
      var place = next - 1;
      while (place >= 0 && _ordered[place] > value) {
        _ordered[place + 1] = _ordered[place];
        place--;
      }
      _ordered[place + 1] = value;
    }
    return _ordered[_middleOfGroup];
  }
}
