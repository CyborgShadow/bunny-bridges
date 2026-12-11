// Bunny Bridges art as SVG text, built in code. No image files.

class BunnyInfo {
  final String name, bg, coat, eye, ears;
  final String? acc;
  final bool teeth;
  const BunnyInfo(this.name, this.bg, this.coat, this.eye, this.ears, {this.acc, this.teeth = false});
}

/// One bunny per burrow number, 1 to 8.
const bunnies = <BunnyInfo>[
  BunnyInfo('Clover', '#ff4f8b', 'white', 'happy', 'up', acc: 'clover'),
  BunnyInfo('Biscuit', '#ff7a00', 'brown', 'dot', 'lop', acc: 'bandana', teeth: true),
  BunnyInfo('Pepper', '#ffd21f', 'gray', 'sparkle', 'up', acc: 'bow'),
  BunnyInfo('Juniper', '#3fb54a', 'cream', 'dot', 'up', acc: 'leaf'),
  BunnyInfo('Waffles', '#00a99d', 'spotted', 'wink', 'lop', acc: 'carrot', teeth: true),
  BunnyInfo('Daisy', '#3a86ff', 'white', 'sleepy', 'up', acc: 'daisy'),
  BunnyInfo('Nutmeg', '#8b5cf6', 'dutch', 'dot', 'up', acc: 'crown'),
  BunnyInfo('Marshmallow', '#e5383b', 'cream', 'happy', 'lop', acc: 'scarf', teeth: true),
];

const _coat = {
  // fur, muzzle, inner ear
  'white': ['#fbf6f0', '#ffffff', '#ffb3c7'],
  'brown': ['#b77a4b', '#f8e6d2', '#ffb4a2'],
  'gray': ['#a3a3b8', '#f1f1f7', '#ffb3c7'],
  'cream': ['#f3d9a8', '#fff8ea', '#ffc2b0'],
  'spotted': ['#fbf6f0', '#ffffff', '#ffb3c7'],
  'dutch': ['#3d3344', '#f7f0f3', '#ff9fb8'],
};
const _dk = '#2a1712';

String _n(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

String _eye(String t, num x, num y) {
  if (t == 'dot') {
    return '<circle cx="${_n(x)}" cy="${_n(y)}" r="4.3" fill="$_dk"/><circle cx="${_n(x + 1.5)}" cy="${_n(y - 1.6)}" r="1.5" fill="#fff"/>';
  }
  if (t == 'sparkle') {
    return '<circle cx="${_n(x)}" cy="${_n(y)}" r="5.4" fill="$_dk"/><circle cx="${_n(x + 1.7)}" cy="${_n(y - 1.9)}" r="1.9" fill="#fff"/><circle cx="${_n(x - 1.6)}" cy="${_n(y + 1.8)}" r="1" fill="#fff"/>';
  }
  if (t == 'sleepy') {
    return '<path d="M${_n(x - 5)} ${_n(y)} Q${_n(x)} ${_n(y + 4.5)} ${_n(x + 5)} ${_n(y)}" stroke="$_dk" stroke-width="3" fill="none" stroke-linecap="round"/>';
  }
  return '<path d="M${_n(x - 5)} ${_n(y + 1.5)} Q${_n(x)} ${_n(y - 5.5)} ${_n(x + 5)} ${_n(y + 1.5)}" stroke="$_dk" stroke-width="3" fill="none" stroke-linecap="round"/>';
}

String _flower(num x, num y, String petal, String mid, {double r = 4.2}) {
  final o = StringBuffer('<g transform="translate(${_n(x)} ${_n(y)})">');
  for (final (dx, dy) in const [(0.0, -1.0), (0.95, -0.31), (0.59, 0.81), (-0.59, 0.81), (-0.95, -0.31)]) {
    o.write('<circle cx="${_n(dx * r * 1.25)}" cy="${_n(dy * r * 1.25)}" r="${_n(r)}" fill="$petal"/>');
  }
  o.write('<circle r="${_n(r * .8)}" fill="$mid"/></g>');
  return o.toString();
}

String bunnySvg(BunnyInfo s, {bool bg = true}) {
  final c = _coat[s.coat]!;
  final fur = c[0], mask = c[1], inner = c[2];
  final line = s.coat == 'white' || s.coat == 'spotted' ? ' stroke="#e6d9cc" stroke-width="1.2"' : '';
  final o = StringBuffer('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">');
  if (bg) {
    o.write(
      '<circle cx="50" cy="52" r="47" fill="${s.bg}"/><ellipse cx="50" cy="91" rx="28" ry="4.5" fill="#000" opacity=".12"/>',
    );
  }
  if (s.ears == 'up') {
    o.write(
      '<g$line fill="$fur"><ellipse cx="36" cy="25" rx="9.5" ry="23" transform="rotate(-12 36 40)"/><ellipse cx="64" cy="25" rx="9.5" ry="23" transform="rotate(12 64 40)"/></g>',
    );
    o.write(
      '<g fill="$inner"><ellipse cx="36" cy="26" rx="4.6" ry="16" transform="rotate(-12 36 40)"/><ellipse cx="64" cy="26" rx="4.6" ry="16" transform="rotate(12 64 40)"/></g>',
    );
  }
  o.write('<ellipse cx="50" cy="61" rx="31" ry="27"$line fill="$fur"/>');
  if (s.coat == 'dutch') {
    o.write(
      '<path d="M44 35 Q50 33 56 35 L58 62 L42 62Z" fill="#f7f0f3"/><path d="M22 70 Q36 62 50 66 Q64 62 78 70 Q72 88 50 88 Q28 88 22 70Z" fill="#f7f0f3"/>',
    );
  }
  if (s.coat == 'spotted') {
    o.write(
      '<ellipse cx="62" cy="52" rx="11" ry="9.5" fill="#e3a971" transform="rotate(-15 62 52)"/><ellipse cx="34" cy="40" rx="6" ry="4.5" fill="#e3a971"/>',
    );
  }
  if (s.ears == 'lop') {
    o.write(
      '<g$line fill="$fur"><ellipse cx="20" cy="56" rx="9" ry="21" transform="rotate(22 20 40)"/><ellipse cx="80" cy="56" rx="9" ry="21" transform="rotate(-22 80 40)"/></g>',
    );
    o.write(
      '<g fill="$inner" opacity=".85"><ellipse cx="21" cy="57" rx="4.3" ry="14" transform="rotate(22 20 40)"/><ellipse cx="79" cy="57" rx="4.3" ry="14" transform="rotate(-22 80 40)"/></g>',
    );
  }
  o.write('<circle cx="44.5" cy="69" r="7.5" fill="$mask"/><circle cx="55.5" cy="69" r="7.5" fill="$mask"/>');
  o.write(
    '<ellipse cx="29" cy="67" rx="5.5" ry="3.4" fill="#ff7f9c" opacity=".55"/><ellipse cx="71" cy="67" rx="5.5" ry="3.4" fill="#ff7f9c" opacity=".55"/>',
  );
  if (s.eye == 'wink') {
    o.write(_eye('dot', 39, 54) + _eye('happy', 61, 54));
  } else {
    o.write(_eye(s.eye, 39, 54) + _eye(s.eye, 61, 54));
  }
  o.write(
    '<g stroke="$_dk" stroke-width="1.2" stroke-linecap="round" opacity=".45"><path d="M38 67 L24 64 M38 70 L24 72 M62 67 L76 64 M62 70 L76 72"/></g>',
  );
  if (s.teeth) {
    o.write('<rect x="47" y="70" width="6" height="6" rx="1.5" fill="#fff" stroke="#e6d9cc" stroke-width="1"/>');
  }
  o.write('<path d="M46.5 62.5 Q50 60.5 53.5 62.5 Q52 66 50 66 Q48 66 46.5 62.5Z" fill="#ff6f9a"/>');
  o.write(
    '<path d="M50 66 V68.5 M45.5 68.5 Q48 71.5 50 68.5 Q52 71.5 54.5 68.5" stroke="$_dk" stroke-width="1.8" fill="none" stroke-linecap="round"/>',
  );
  switch (s.acc) {
    case 'clover':
      o.write(
        '<g transform="translate(70 37) rotate(20)"><circle cx="-3.4" cy="-3" r="4" fill="#3fb54a"/><circle cx="3.4" cy="-3" r="4" fill="#3fb54a"/><circle cx="0" cy="2.6" r="4" fill="#3fb54a"/><path d="M0 2 Q2 8 5 10" stroke="#2a8a36" stroke-width="1.6" fill="none"/></g>',
      );
    case 'daisy':
      o.write(_flower(30, 38, '#ffffff', '#ffd23f'));
    case 'bandana':
      o.write(
        '<path d="M24 80 Q50 92 76 80 L64 95 Q50 100 36 95Z" fill="#3a86ff"/><circle cx="44" cy="91" r="1.6" fill="#fff"/><circle cx="55" cy="92" r="1.6" fill="#fff"/><circle cx="50" cy="96" r="1.4" fill="#fff"/>',
      );
    case 'bow':
      o.write(
        '<g transform="translate(68 37) rotate(18)"><path d="M0 0 L-10 -7 L-10 7Z M0 0 L10 -7 L10 7Z" fill="#ff4f8b" stroke="#d81b60" stroke-width="1.5" stroke-linejoin="round"/><circle r="3" fill="#d81b60"/></g>',
      );
    case 'leaf':
      o.write(
        '<g transform="translate(50 36)"><path d="M0 0 Q-11 -9 -3 -20 Q8 -11 0 0Z" fill="#57cc99" stroke="#2d9c6a" stroke-width="1.5"/><path d="M-1 -2 L-3 -16" stroke="#2d9c6a" stroke-width="1.3"/></g>',
      );
    case 'carrot':
      o.write(
        '<g transform="translate(74 82) rotate(35)"><path d="M-5 -8 Q0 -10 5 -8 L1 12 Q0 14 -1 12Z" fill="#ff8a00" stroke="#d96d00" stroke-width="1.2"/><path d="M-2 -4 H1 M-1 1 H2 M-1 6 H1" stroke="#d96d00" stroke-width="1.1"/><path d="M0 -9 L-4 -16 M0 -9 L0 -17 M0 -9 L4 -16" stroke="#3fb54a" stroke-width="2.4" stroke-linecap="round"/></g>',
      );
    case 'crown':
      o.write(
        '<path d="M39 37 L40 24 L45 30 L50 20 L55 30 L60 24 L61 37Z" fill="#ffd23f" stroke="#d99a00" stroke-width="2" stroke-linejoin="round"/><circle cx="50" cy="32" r="2.4" fill="#ff3d7f"/>',
      );
    case 'scarf':
      o.write(
        '<path d="M25 80 Q50 92 75 80 L76 86 Q50 99 24 86Z" fill="#3fb54a"/><path d="M62 88 L66 99 L74 97 L69 86Z" fill="#3fb54a"/><path d="M30 83 L33 89 M40 87 L42 93 M52 89 L53 95" stroke="#2a8a36" stroke-width="1.6"/>',
      );
  }
  o.write('</svg>');
  return o.toString();
}

final List<String> bunnySvgs = [for (final b in bunnies) bunnySvg(b)];
final List<String> bunnyHeads = [for (final b in bunnies) bunnySvg(b, bg: false)];

/// Fur and inner-ear colors of each bunny.
List<String> coatOf(BunnyInfo b) => _coat[b.coat]!;

const heartSvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="M12 21s-8-5.2-8-11a4.5 4.5 0 0 1 8-2.8A4.5 4.5 0 0 1 20 10c0 5.8-8 11-8 11z" fill="#ff3d7f" stroke="#2a1442" stroke-width="1.6"/></svg>';
const cloudSvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 120 60"><path d="M20 50 Q0 50 6 36 Q4 22 22 24 Q28 6 50 12 Q66 0 80 16 Q104 12 104 32 Q120 38 108 50Z" fill="#000"/></svg>';
const carrotSvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40"><g transform="translate(20 22) rotate(35)"><path d="M-6 -9 Q0 -12 6 -9 L1 14 Q0 16 -1 14Z" fill="#ff8a00" stroke="#2a1442" stroke-width="1.6" stroke-linejoin="round"/><path d="M0 -10 L-5 -18 M0 -10 L0 -19 M0 -10 L5 -18" stroke="#3fb54a" stroke-width="3" stroke-linecap="round"/></g></svg>';
const bridgeSvg =
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 40 40"><circle cx="7" cy="20" r="6" fill="#ff4f8b" stroke="#2a1442" stroke-width="1.6"/><circle cx="33" cy="20" r="6" fill="#3a86ff" stroke="#2a1442" stroke-width="1.6"/><rect x="13" y="15" width="14" height="4" rx="1" fill="#c98a4b" stroke="#2a1442" stroke-width="1.2"/><rect x="13" y="21" width="14" height="4" rx="1" fill="#c98a4b" stroke="#2a1442" stroke-width="1.2"/></svg>';

/// Line icons (24×24), tinted when drawn.
const icons = <String, String>{
  'check': '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
  'drag': '<circle cx="5" cy="12" r="3"/><path d="M9 12h11M17 9l3 3-3 3"/>',
  'undo': '<path d="M9 14 4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>',
  'hint': '<path d="M9 18h6M10 22h4M12 2a7 7 0 0 0-4 12.7V16h8v-1.3A7 7 0 0 0 12 2z"/>',
  'menu': '<path d="M4 7h16M4 12h16M4 17h16"/>',
  'close': '<path d="M6 6l12 12M18 6 6 18"/>',
  'grid': '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
  'restart': '<path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5"/>',
  'help': '<circle cx="12" cy="12" r="10"/><path d="M9.1 9a3 3 0 0 1 5.8 1c0 2-3 3-3 3M12 17h.01"/>',
  'stats': '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
  'soundOn': '<path d="M11 5 6 9H3v6h3l5 4z" fill="#000"/><path d="M15.5 8.5a5 5 0 0 1 0 7M18.5 5.5a9 9 0 0 1 0 13"/>',
  'soundOff': '<path d="M11 5 6 9H3v6h3l5 4z" fill="#000"/><path d="m16 9 6 6M22 9l-6 6"/>',
};
