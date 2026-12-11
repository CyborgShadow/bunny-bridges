import 'package:flutter/widgets.dart';

/// Colors in light and dark versions: a spring meadow by day, a starry pond by night.
class Pal {
  final Color bg, ink, soft, surf, panel, line, cloud;
  const Pal(this.bg, this.ink, this.soft, this.surf, this.panel, this.line, this.cloud);
  static const light = Pal(
    Color(0xFF8EE3A2),
    Color(0xFF2A1442),
    Color(0xFF4F3A63),
    Color(0xFFFFFAF2),
    Color(0xFFF6FFF4),
    Color(0xFF2A1442),
    Color(0x8CFFFFFF),
  );
  static const dark = Pal(
    Color(0xFF0F1D33),
    Color(0xFFF1F6FF),
    Color(0xFFB9C8E4),
    Color(0xFF1E3050),
    Color(0xFF172842),
    Color(0xFF7EE0A0),
    Color(0x0FF1F6FF),
  );
  static Pal of(BuildContext c) => MediaQuery.platformBrightnessOf(c) == Brightness.dark ? dark : light;
}

const accent = Color(0xFFFF3D7F);
const plum = Color(0xFF2A1442);

TextStyle fredoka(double size, Color color, {double weight = 600, double height = 1.15}) => TextStyle(
  fontFamily: 'Fredoka',
  fontSize: size,
  color: color,
  height: height,
  fontVariations: [FontVariation('wght', weight)],
);

TextStyle nunito(double size, Color color, {double weight = 700, double height = 1.4}) => TextStyle(
  fontFamily: 'Nunito',
  fontSize: size,
  color: color,
  height: height,
  fontVariations: [FontVariation('wght', weight)],
);

/// The pond the burrows sit in.
Color pondOf(BuildContext c) =>
    MediaQuery.platformBrightnessOf(c) == Brightness.dark ? const Color(0xFF1B3A66) : const Color(0xFF7FD3F7);
Color pondDeepOf(BuildContext c) =>
    MediaQuery.platformBrightnessOf(c) == Brightness.dark ? const Color(0xFF14305A) : const Color(0xFF5CC2EE);
