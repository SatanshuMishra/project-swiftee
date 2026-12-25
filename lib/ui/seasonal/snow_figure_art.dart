import 'dart:math' as math;

import 'package:flutter/foundation.dart';

const String _twig = '#8A6A58';
const String _coal = '#3B2F2F';
const List<String> _bracelet = [
  '#F5E5D4',
  '#D4A0A0',
  '#6FA8DC',
  '#E97F6A',
  '#FBF0E6',
];

@immutable
final class SnowArtColors {
  const SnowArtColors({
    required this.cap,
    required this.shade,
    required this.edge,
  });

  final String cap;
  final String shade;
  final String edge;

  @override
  bool operator ==(Object other) =>
      other is SnowArtColors &&
      other.cap == cap &&
      other.shade == shade &&
      other.edge == edge;

  @override
  int get hashCode => Object.hash(cap, shade, edge);
}

@immutable
final class SnowFigureArt {
  SnowFigureArt({
    required this.base,
    required this.middle,
    required List<String> pieces,
    required this.hat,
  }) : pieces = List.unmodifiable(pieces);

  final String base;
  final String middle;
  final List<String> pieces;
  final String hat;
}

@immutable
final class SnowmanArt {
  const SnowmanArt({
    required this.eyes,
    required this.nose,
    required this.smile,
    required this.arms,
    required this.buttons,
    required this.scarf,
    required this.item,
    required this.hat,
    required this.cardigan,
  });

  final String eyes;
  final String nose;
  final String smile;
  final String arms;
  final String buttons;
  final String scarf;
  final String item;
  final String hat;
  final bool cardigan;

  List<String> get pieces =>
      List.unmodifiable([eyes, nose, smile, arms, buttons, scarf, item, hat]);
}

final class _EraOutfit {
  const _EraOutfit({
    this.scarf,
    this.hat,
    this.hand,
    this.face,
    this.cardigan = false,
  });

  final List<String>? scarf;
  final String? hat;
  final String? hand;
  final String? face;
  final bool cardigan;
}

String _n(num value) {
  final rounded = (value * 1000).round() / 1000;
  return rounded == rounded.roundToDouble()
      ? rounded.toInt().toString()
      : rounded.toString();
}

String _scarf(
  String main,
  String stripe, {
  double y = 77,
  double cx = 60,
  double half = 19,
}) =>
    '<path d="M${_n(cx - half)} ${_n(y - 5)} Q${_n(cx)} ${_n(y + 7)} '
    '${_n(cx + half)} ${_n(y - 5)} L${_n(cx + half + 2)} ${_n(y + 4)} '
    'Q${_n(cx)} ${_n(y + 17)} ${_n(cx - half - 2)} ${_n(y + 4)} Z" '
    'fill="$main"/>'
    '<path d="M${_n(cx + 7)} ${_n(y + 6)} L${_n(cx + 18)} ${_n(y + 5)} '
    'L${_n(cx + 23)} ${_n(y + 36)} L${_n(cx + 11)} ${_n(y + 38)} Z" '
    'fill="$main"/>'
    '<path d="M${_n(cx + 10)} ${_n(y + 24)} L${_n(cx + 21)} ${_n(y + 22.6)} '
    'M${_n(cx + 10.6)} ${_n(y + 30)} L${_n(cx + 22)} ${_n(y + 28.6)}" '
    'stroke="$stripe" stroke-width="2.4"/>'
    '<path d="M${_n(cx - 11)} ${_n(y + 1.5)} L${_n(cx - 12.6)} ${_n(y + 10)} '
    'M${_n(cx + 1)} ${_n(y + 3)} L${_n(cx + 1)} ${_n(y + 12)}" '
    'stroke="$stripe" stroke-width="2.4"/>';

String _beanie(String main, String band, [String extra = '']) =>
    '<path d="M39 50 C38 28 50 20 60 20 C70 20 82 28 81 50 Z" fill="$main"/>'
    '<rect x="37" y="43" width="46" height="10" rx="5" fill="$band"/>'
    '<circle cx="60" cy="18" r="6.5" fill="$band"/>$extra';

String _star(double x, double y, double r, String fill) {
  final points = [
    for (var i = 0; i < 10; i++)
      () {
        final a = (i * math.pi) / 5 - math.pi / 2;
        final q = i.isOdd ? r * 0.45 : r;
        return '${(x + math.cos(a) * q).toStringAsFixed(1)},'
            '${(y + math.sin(a) * q).toStringAsFixed(1)}';
      }(),
  ];
  return '<polygon points="${points.join(' ')}" fill="$fill"/>';
}

String _heart(double x, double y, double s) =>
    '<path d="M${_n(x)} ${_n(y + 5 * s)} '
    'C${_n(x - 9 * s)} ${_n(y - 1 * s)} ${_n(x - 5 * s)} ${_n(y - 7 * s)} '
    '${_n(x)} ${_n(y - 2.6 * s)} '
    'C${_n(x + 5 * s)} ${_n(y - 7 * s)} ${_n(x + 9 * s)} ${_n(y - 1 * s)} '
    '${_n(x)} ${_n(y + 5 * s)}Z" fill="#C8456B" stroke="#8E2B49" '
    'stroke-width="1"/>';

String _plume(double angle, double tall, String fill) =>
    '<g transform="rotate(${_n(angle)} 60 40)">'
    '<path d="M60 40 C50 26 52 ${_n(40 - tall)} 60 ${_n(34 - tall)} '
    'C68 ${_n(40 - tall)} 70 26 60 40Z" fill="$fill"/>'
    '<path d="M60 38 L60 ${_n(40 - tall)}" stroke="#FFD9B8" '
    'stroke-width="1.2" opacity=".7"/></g>';

final Map<String, _EraOutfit> _outfits = {
  'ts': const _EraOutfit(
    scarf: ['#4F8A63', '#D9E8D2'],
    hat:
        '<path d="M22 46 C32 52 40 44 46 45 L74 45 C80 44 88 52 98 46 '
        'C92 58 28 58 22 46Z" fill="#B98B5E"/>'
        '<path d="M42 47 C41 30 48 21 55 25 C59 28 61 28 65 25 C72 21 79 30 '
        '78 47Z" fill="#C99C6E"/>'
        '<path d="M42.4 41 L77.8 41 L78 47 L42 47Z" fill="#7B4F2E"/>',
  ),
  'fearless': const _EraOutfit(
    scarf: ['#D9AE4A', '#FFF1C9'],
    hand:
        '<circle cx="15" cy="78" r="11" fill="#D9AE4A"/>'
        '<text x="15" y="82" font-size="11" font-weight="700" '
        'text-anchor="middle" fill="#3B2F2F">13</text>',
  ),
  'speaknow': const _EraOutfit(
    scarf: ['#8E63A0', '#E6D3EE'],
    hat:
        '<path d="M43 44 L40 24 L51 34 L60 19 L69 34 L80 24 L77 44Z" '
        'fill="#E3BE62"/>'
        '<circle cx="60" cy="37" r="3" fill="#8E63A0"/>'
        '<circle cx="49" cy="39" r="2" fill="#8E63A0"/>'
        '<circle cx="71" cy="39" r="2" fill="#8E63A0"/>',
  ),
  'red': const _EraOutfit(
    scarf: ['#C23A35', '#8E2320'],
    hat:
        '<ellipse cx="60" cy="44" rx="33" ry="6.5" fill="#241E1D"/>'
        '<path d="M41 43 C40 24 48 21 60 21 C72 21 80 24 79 43Z" '
        'fill="#2E2726"/>'
        '<path d="M41 36 L79 36 L79.2 43 L40.8 43Z" fill="#C23A35"/>',
  ),
  '1989': const _EraOutfit(
    scarf: ['#8CC4DE', '#F4FAFC'],
    face:
        '<circle cx="51" cy="54" r="7.4" fill="#241E1D"/>'
        '<circle cx="69" cy="54" r="7.4" fill="#241E1D"/>'
        '<path d="M58 53 Q60 51 62 53 M43.6 53 L40 51 M76.4 53 L80 51" '
        'stroke="#241E1D" stroke-width="2" fill="none"/>'
        '<path d="M47.5 51 L50 49.4 M65.5 51 L68 49.4" stroke="#8CC4DE" '
        'stroke-width="1.6"/>',
  ),
  'rep': _EraOutfit(
    scarf: const ['#2B2626', '#8C8C94'],
    hat: _beanie('#2B2626', '#3A3434'),
  ),
  'lover': _EraOutfit(
    scarf: const ['#E9A3BE', '#A9D3E8'],
    face:
        '${_heart(50.5, 54, 1.25)}${_heart(69.5, 54, 1.25)}'
        '<path d="M57.5 52 L62.5 52" stroke="#8E2B49" stroke-width="1.6"/>',
  ),
  'folklore': const _EraOutfit(cardigan: true),
  'evermore': const _EraOutfit(
    scarf: ['#B5703A', '#5E3420'],
    hat:
        '<path d="M40 52 C38 32 50 30 60 30 C70 30 82 32 80 52 C76 42 68 39 '
        '60 39 C52 39 44 42 40 52Z" fill="#C08A52"/>'
        '<g fill="#C08A52" stroke="#9A6A3A" stroke-width="1">'
        '<ellipse cx="83" cy="58" rx="5.4" ry="7"/>'
        '<ellipse cx="86" cy="69" rx="5.2" ry="7"/>'
        '<ellipse cx="87" cy="80" rx="4.8" ry="6.6"/>'
        '<ellipse cx="87" cy="90" rx="4.2" ry="6"/></g>'
        '<path d="M82 96 L92 96 L87 99Z M82 102 L92 102 L87 99Z" '
        'fill="#3B2F2F"/>',
  ),
  'midnights': _EraOutfit(
    scarf: const ['#5B5FA0', '#C9CCF2'],
    hat: _beanie(
      '#4A4E8C',
      '#7C80C4',
      _star(51, 33, 3.6, '#E8E6FF') +
          _star(67, 29, 2.8, '#E8E6FF') +
          _star(70, 38, 2, '#E8E6FF'),
    ),
  ),
  'ttpd': const _EraOutfit(
    scarf: ['#F3EDE2', '#B9AD98'],
    hand:
        '<path d="M14 82 C4 62 8 40 24 30 C26 50 22 68 14 82Z" '
        'fill="#F3EDE2" stroke="#B9AD98" stroke-width="1"/>'
        '<path d="M12 90 L22 38" stroke="#6B5B45" stroke-width="1.6"/>',
  ),
  'showgirl': _EraOutfit(
    scarf: const ['#3FA79B', '#C9F0E6'],
    hat:
        '${_plume(-46, 24, '#E8763A')}${_plume(46, 24, '#E8763A')}'
        '${_plume(-23, 31, '#F08F4B')}${_plume(23, 31, '#F08F4B')}'
        '${_plume(0, 35, '#F6A661')}'
        '<path d="M42 46 Q60 34 78 46 L77 50 Q60 40 43 50Z" fill="#3FA79B"/>'
        '<circle cx="60" cy="41" r="3.4" fill="#C9F0E6"/>',
  ),
};

final String _cardigan =
    '<path d="M31.4 94 C33 78 45 70.5 60 70.5 C75 70.5 87 78 88.6 94 '
    'C89.6 110 80 125 60 126.5 C40 125 30.4 110 31.4 94Z" fill="#EFE6D6"/>'
    '<path d="M60 72 L60 126.5" stroke="#3B2F2F" stroke-width="2.6"/>'
    '<path d="M45 74.5 Q52 88 60 96 Q68 88 75 74.5" fill="none" '
    'stroke="#3B2F2F" stroke-width="2.6"/>'
    '<circle cx="64.6" cy="103" r="2.1" fill="#3B2F2F"/>'
    '<circle cx="64.6" cy="112" r="2.1" fill="#3B2F2F"/>'
    '${_star(39.5, 101, 4, '#B9BCC6')}${_star(81, 98, 4, '#B9BCC6')}';

_EraOutfit _outfitOf(String eraKey) =>
    _outfits[eraKey] ??
    (throw ArgumentError.value(eraKey, 'eraKey', 'is no curated era'));

const String snowMisuViewBox = '-8 0 104 128';

const double snowmanPieceLeft = -3.2;
const double snowmanPieceTop = -3.2;
const double snowmanPieceWidth = 6.4;
const double snowmanPieceHeight = 6.8;
const double snowmanArtUnit = 20.5;
const double snowmanBelowCentre = 41 / snowmanArtUnit;
const double snowmanBelowRadius = 28 / snowmanArtUnit;

final String _snowmanPieceViewBox = [
  60 + snowmanPieceLeft * snowmanArtUnit,
  58 + snowmanPieceTop * snowmanArtUnit,
  snowmanPieceWidth * snowmanArtUnit,
  snowmanPieceHeight * snowmanArtUnit,
].map(_n).join(' ');

String _picture(String viewBox, String body) =>
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox">$body</svg>';

String _snowmanPiece(String body) =>
    body.isEmpty ? '' : _picture(_snowmanPieceViewBox, body);

SnowmanArt snowmanPieces(String eraKey, SnowArtColors colors) {
  final era = _outfitOf(eraKey);
  final scarf = era.scarf;
  final cardigan = era.cardigan || scarf == null;
  return SnowmanArt(
    eyes: _snowmanPiece(
      era.face ??
          '<circle cx="52" cy="54" r="2.7" fill="$_coal"/>'
              '<circle cx="68" cy="54" r="2.7" fill="$_coal"/>',
    ),
    nose: _snowmanPiece('<path d="M59 58 L74 61.5 L59 63.6Z" fill="#E97F6A"/>'),
    smile: _snowmanPiece(
      '<path d="M52 67.4 Q59 72.4 67 68" stroke="$_coal" '
      'stroke-width="1.9" stroke-linecap="round" stroke-dasharray="0.1 3.6" '
      'fill="none"/>',
    ),
    arms: _snowmanPiece(
      '<path d="M35 96 L15 78 M22 84 L13 86 M86 94 L107 80 M100 85 L108 88" '
      'stroke="$_twig" stroke-width="3" stroke-linecap="round" fill="none"/>',
    ),
    buttons: _snowmanPiece(
      '<circle cx="60" cy="98" r="3" fill="${_bracelet[3]}"/>'
      '<circle cx="60" cy="109" r="3" fill="${_bracelet[2]}"/>',
    ),
    scarf: _snowmanPiece(cardigan ? _cardigan : _scarf(scarf[0], scarf[1])),
    item: _snowmanPiece(era.hand ?? ''),
    hat: _snowmanPiece(era.hat ?? ''),
    cardigan: cardigan,
  );
}

SnowFigureArt snowMisuArt(String eraKey, SnowArtColors colors) {
  final colorsOfScarf = _outfitOf(eraKey).scarf ?? const ['#EFE6D6', _coal];
  const loaf =
      'M4 74 C1 96 -2 108 3 117 C7 125 16 126 26 126 H62 C72 126 80 125 '
      '84 117 C89 108 86 96 83 74Z';
  return SnowFigureArt(
    base: _picture(
      snowMisuViewBox,
      '<defs><clipPath id="loaf"><path d="$loaf"/></clipPath></defs>'
      '<path d="$loaf" fill="${colors.shade}" stroke="${colors.edge}"/>'
      '<path d="M-2 66 H70.4 C71.6 90 74 107 63 119 H-6Z" '
      'fill="${colors.cap}" clip-path="url(#loaf)"/>'
      '<path d="M22 110 Q30 104 38 110 M50 110 Q58 104 66 110" '
      'stroke="${colors.shade}" stroke-width="2.4" stroke-linecap="round" '
      'fill="none"/>',
    ),
    middle: _picture(
      snowMisuViewBox,
      '<path d="M11 9 C20 16 31 19 43.5 19 C56 19 67 16 76 9 C78 34 80 56 '
      '83 78 H4 C7 56 9 34 11 9Z" fill="${colors.shade}"/>'
      '<path d="M4 78 C7 56 9 34 11 9 C20 16 31 19 43.5 19 C56 19 67 16 76 9 '
      'C78 34 80 56 83 78" fill="none" stroke="${colors.edge}" '
      'stroke-linejoin="round"/>'
      '<path d="M11 9 C20 16 31 19 43.5 19 C52 19 60 17.6 66.6 14.6 '
      'C68.6 38 70 58 71 78 L71.05 79 H4 V78 C7 56 9 34 11 9Z" '
      'fill="${colors.cap}"/>',
    ),
    pieces: [
      _picture(
        snowMisuViewBox,
        '<g stroke="$_twig" stroke-width="2" stroke-linecap="round">'
        '<path d="M70 36 L88 30 M70 41 L90 41 M70 46 L88 52 M18 36 L0 30 '
        'M18 41 L-2 41 M18 46 L0 52"/></g>',
      ),
      _picture(
        snowMisuViewBox,
        '<circle cx="31" cy="37" r="4.2" fill="#6FA8DC" stroke="#000000" '
        'stroke-opacity="0.18"/>'
        '<circle cx="56" cy="37" r="4.2" fill="#6FA8DC" stroke="#000000" '
        'stroke-opacity="0.18"/>',
      ),
      _picture(
        snowMisuViewBox,
        '<ellipse cx="43.5" cy="42" rx="8" ry="5.6" fill="$_coal"/>'
        '<circle cx="39.5" cy="47.6" r="3.5" stroke="$_coal" '
        'stroke-width="2" fill="none"/>'
        '<circle cx="47.5" cy="47.6" r="3.5" stroke="$_coal" '
        'stroke-width="2" fill="none"/>',
      ),
      _picture(
        snowMisuViewBox,
        _scarf(colorsOfScarf[0], colorsOfScarf[1], y: 66, cx: 43.5, half: 35),
      ),
    ],
    hat: _picture(snowMisuViewBox, ''),
  );
}
