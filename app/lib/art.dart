// All art is vector, built from SVG shapes in code. No image files.
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'art_svg.dart';
export 'art_svg.dart';

Color hex(String h) => Color(int.parse('ff${h.substring(1)}', radix: 16));

/// Burrow colors for numbers 1 to 8 (index 0 is the number 1).
final List<Color> burrowColors = [for (final b in bunnies) hex(b.bg)];

/// Fur and inner-ear colors of each bunny, for the ears peeking out of a burrow.
final List<Color> bunnyFur = [for (final b in bunnies) hex(coatOf(b)[0])];
final List<Color> bunnyInner = [for (final b in bunnies) hex(coatOf(b)[2])];

class Bunny extends StatelessWidget {
  final int index;
  final double? size;
  final bool head;
  const Bunny(this.index, {super.key, this.size, this.head = false});
  @override
  Widget build(BuildContext context) => SvgPicture.string(
    head ? bunnyHeads[index] : bunnySvgs[index],
    width: size,
    height: size,
    excludeFromSemantics: true,
  );
}

class SvgIcon extends StatelessWidget {
  final String svg;
  final double size;
  const SvgIcon(this.svg, {super.key, this.size = 22});
  @override
  Widget build(BuildContext context) => SvgPicture.string(svg, width: size, height: size, excludeFromSemantics: true);
}

class HeartIcon extends StatelessWidget {
  final double size;
  const HeartIcon({super.key, this.size = 22});
  @override
  Widget build(BuildContext context) => SvgIcon(heartSvg, size: size);
}

class LineIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  final double stroke;
  const LineIcon(this.name, {super.key, this.size = 22, required this.color, this.stroke = 2.4});
  @override
  Widget build(BuildContext context) => SvgPicture.string(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="#000" stroke-width="$stroke" stroke-linecap="round" stroke-linejoin="round">${icons[name]}</svg>',
    width: size,
    height: size,
    excludeFromSemantics: true,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
  );
}
