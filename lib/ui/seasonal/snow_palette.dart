import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

@immutable
final class SnowPalette {
  const SnowPalette._({
    required this.brightness,
    required this.flake,
    required this.cap,
    required this.shade,
    required this.edge,
    required this.farDrift,
    required this.tintedFlake,
  });

  factory SnowPalette.of(Brightness brightness, Color era) =>
      switch (brightness) {
        Brightness.dark => SnowPalette._(
          brightness: brightness,
          flake: const Color(0xFFF8F0EA),
          cap: const Color(0xFFFBF4EE),
          shade: Color.lerp(const Color(0xFFC9C3CF), era, 0.34)!,
          edge: null,
          farDrift: Color.lerp(
            const Color(0xFF6B6470),
            era,
            0.40,
          )!.withValues(alpha: 0.5),
          tintedFlake: Color.lerp(era, const Color(0xFFFFFFFF), 0.38)!,
        ),
        Brightness.light => SnowPalette._(
          brightness: brightness,
          flake: const Color(0xFF93A4C2),
          cap: const Color(0xFFFFFFFF),
          shade: Color.lerp(const Color(0xFFB4C4DF), era, 0.14)!,
          edge: Color.lerp(const Color(0xFF8DA1C6), era, 0.20)!,
          farDrift: const Color(0xFFDCE4F0).withValues(alpha: 0.9),
          tintedFlake: Color.lerp(era, const Color(0xFFFFFFFF), 0.12)!,
        ),
      };

  static const double edgeWidth = 0.9;
  static const Color neutralEra = Color(0xFF808080);

  final Brightness brightness;
  final Color flake;
  final Color cap;
  final Color shade;
  final Color? edge;
  final Color farDrift;
  final Color tintedFlake;

  @override
  bool operator ==(Object other) =>
      other is SnowPalette &&
      other.brightness == brightness &&
      other.flake == flake &&
      other.cap == cap &&
      other.shade == shade &&
      other.edge == edge &&
      other.farDrift == farDrift &&
      other.tintedFlake == tintedFlake;

  @override
  int get hashCode =>
      Object.hash(brightness, flake, cap, shade, edge, farDrift, tintedFlake);
}
