import 'package:flutter/widgets.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../art.dart';
import '../engine.dart' show levelCfg, sizeName, sizes;
import '../game.dart';
import 'theme.dart';
import 'widgets.dart';

const siteUrl = 'https://cyborgshadow.github.io/bunny-bridges/';

/// Privacy policy and terms are shared by every CyborgShadow game.
void openLink(String page) =>
    launchUrl(Uri.parse('https://cyborgshadow.com/$page'), mode: LaunchMode.externalApplication);

/// Card that holds a pop-up's content; scrolls when the text is large.
class SheetCard extends StatelessWidget {
  final List<Widget> children;
  final bool center;
  const SheetCard({super.key, required this.children, this.center = false});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    final w = MediaQuery.sizeOf(context).width;
    final small = w <= 600;
    final maxW = w > 600 && w <= 1100 ? 520.0 : 460.0;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxW),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: p.panel,
          border: Border.all(color: p.line, width: 4),
          borderRadius: BorderRadius.circular(small ? 18 : 22),
          boxShadow: [BoxShadow(color: p.line, offset: const Offset(0, 8))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(small ? 14 : 18),
          child: SingleChildScrollView(
            padding: EdgeInsets.all(small ? 16 : 20),
            child: Column(
              crossAxisAlignment: center ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var k = 0; k < children.length; k++) ...[if (k > 0) const SizedBox(height: 14), children[k]],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget h2(BuildContext c, String t, {double? size, TextAlign align = TextAlign.start}) {
  final small = MediaQuery.sizeOf(c).width <= 600;
  return Semantics(
    header: true,
    child: Text(t, textAlign: align, style: fredoka(size ?? (small ? 24 : 28), Pal.of(c).ink)),
  );
}

Widget h3(BuildContext c, String t) => Padding(
  padding: const EdgeInsets.only(bottom: 6),
  child: Text(t, style: nunito(15, Pal.of(c).soft, weight: 700)),
);

Widget stat(BuildContext c, String t, {TextAlign align = TextAlign.start, double weight = 700}) => Text(
  t,
  textAlign: align,
  style: nunito(16, Pal.of(c).soft, weight: weight),
);

/// Two buttons side by side on wide screens, stacked on phones.
Widget pair(BuildContext c, Widget a, Widget b) {
  if (MediaQuery.sizeOf(c).width >= 600) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: a),
          const SizedBox(width: 10),
          Expanded(child: b),
        ],
      ),
    );
  }
  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [a, const SizedBox(height: 10), b]);
}

class BigBtn extends StatelessWidget {
  final int bunny;
  final String title, sub;
  final bool hot;
  final VoidCallback onTap;
  const BigBtn({
    super.key,
    required this.bunny,
    required this.title,
    required this.sub,
    this.hot = false,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return Press(
      onTap: onTap,
      color: hot ? accent : p.surf,
      shadow: p.line,
      radius: 16,
      minHeight: 64,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        children: [
          Bunny(bunny, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: fredoka(19, hot ? const Color(0xFFFFFFFF) : p.ink)),
                Text(sub, style: nunito(14, hot ? const Color(0xFFFFE3EE) : p.soft, weight: 700, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Seg<T> extends StatelessWidget {
  final List<(T, String)> items;
  final T value;
  final ValueChanged<T> onPick;
  const Seg({super.key, required this.items, required this.value, required this.onPick});
  @override
  Widget build(BuildContext context) {
    final p = Pal.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final perRow = (box.maxWidth / 62).floor().clamp(1, items.length);
        final w = (box.maxWidth - (perRow - 1) * 6) / perRow;
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final it in items)
              SizedBox(
                width: w,
                child: Press(
                  onTap: () => onPick(it.$1),
                  selected: it.$1 == value,
                  color: it.$1 == value ? p.ink : p.surf,
                  shadow: const Color(0x00000000),
                  radius: 12,
                  border: Border.all(color: it.$1 == value ? p.ink : p.line, width: 2),
                  padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
                  child: Center(
                    child: Text(
                      it.$2,
                      textAlign: TextAlign.center,
                      style: fredoka(15, it.$1 == value ? p.bg : p.ink, height: 1.1),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ---------------------------------------------------------------- sheets

Widget startSheet(BuildContext c, Game g) {
  final small = MediaQuery.sizeOf(c).width <= 600;
  return SheetCard(
    center: true,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Transform.translate(
            offset: const Offset(8, 0),
            child: Bob(1, size: small ? 64 : 84, phase: .33),
          ),
          Bob(0, size: small ? 84 : 108),
          Transform.translate(
            offset: const Offset(-8, 0),
            child: Bob(5, size: small ? 64 : 84, phase: .66),
          ),
        ],
      ),
      h2(c, 'Bunny Bridges', size: small ? 34 : 44, align: TextAlign.center),
      stat(
        c,
        'A cozy bridge puzzle. Link every burrow so all the bunnies can visit each other.',
        align: TextAlign.center,
      ),
      SizedBox(
        width: double.infinity,
        child: Btn('Play', hot: true, fontSize: 20, minHeight: 56, onTap: g.playPressed),
      ),
      SizedBox(
        width: double.infinity,
        child: pair(
          c,
          Btn(g.o.music ? 'Music on' : 'Music off', onTap: () => g.setOption('music', !g.o.music)),
          Btn(g.o.sfx ? 'Sounds on' : 'Sounds off', onTap: () => g.setOption('sfx', !g.o.sfx)),
        ),
      ),
    ],
  );
}

Widget menuSheet(BuildContext c, Game g) {
  final lc = levelCfg(g.p.level), now = DateTime.now(), dd = g.p.daily[dayKey(now)];
  final best = g.p.best['${g.pick.size}-${g.pick.d}'];
  final pn = sizeName(g.pick.size), pdn = diffNames[g.pick.d];
  return SheetCard(
    children: [
      h2(c, 'Pick a puzzle'),
      BigBtn(
        bunny: 3,
        title: 'Level ${g.p.level}',
        sub: '${sizeName(lc.size)} · ${diffNames[lc.d]}',
        hot: true,
        onTap: g.startLevel,
      ),
      BigBtn(
        bunny: 6,
        title: 'Daily puzzle',
        sub:
            '${dayLabel(now)} · ${dd != null ? 'solved in ${fmt(dd)}' : '${sizeName(dailySize)} ${diffNames[dailyDiff]}, new today'}'
            '${g.p.streak > 1 ? ' · ${g.p.streak}-day streak' : ''}',
        onTap: g.startDaily,
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          h3(c, 'Free play'),
          Seg<int>(
            items: [for (var k = 0; k < sizes.length; k++) (k, sizeName(k))],
            value: g.pick.size,
            onPick: (k) => g.setPick(size: k),
          ),
          const SizedBox(height: 6),
          Seg<int>(
            items: [for (var d = 0; d < 3; d++) (d, diffNames[d])],
            value: g.pick.d,
            onPick: (d) => g.setPick(d: d),
          ),
          const SizedBox(height: 8),
          Btn('Start free play', onTap: g.startFree),
        ],
      ),
      stat(
        c,
        '${g.p.wins} puzzle${g.p.wins == 1 ? '' : 's'} solved in all. '
        '${best != null ? 'Best $pn $pdn: ${fmt(best)}.' : 'No $pn $pdn solved yet.'}',
      ),
      Btn(
        'Your progress',
        onTap: () {
          g.click();
          g.open(Sheet.stats);
        },
      ),
      Btn('Keep playing', onTap: g.close),
    ],
  );
}

Widget howSheet(BuildContext c, Game g) {
  final p = Pal.of(c);
  Widget line(Widget icon, List<InlineSpan> spans) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(width: 34, height: 34, child: icon),
      const SizedBox(width: 14),
      Expanded(
        child: Text.rich(TextSpan(children: spans), style: nunito(16, p.ink, weight: 400, height: 1.35)),
      ),
    ],
  );
  TextSpan b(String t) => TextSpan(
    text: t,
    style: const TextStyle(fontVariations: [FontVariation('wght', 800)]),
  );
  Widget num(int n) => Container(
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: burrowColors[n - 1],
      shape: BoxShape.circle,
      border: Border.all(color: p.line, width: 2),
    ),
    child: Text(
      '$n',
      textScaler: TextScaler.noScaling,
      style: fredoka(18, n == 3 ? plum : const Color(0xFFFFFFFF), weight: 700, height: 1),
    ),
  );
  return SheetCard(
    children: [
      h2(c, 'How to play'),
      line(num(3), [
        const TextSpan(text: 'Each burrow needs '),
        b('exactly its number'),
        const TextSpan(text: ' of bridges.'),
      ]),
      line(const SvgIcon(bridgeSvg, size: 34), [
        const TextSpan(text: 'Bridges run '),
        b('straight across or down'),
        const TextSpan(text: ', at most '),
        b('two'),
        const TextSpan(text: ' between the same burrows, and they never cross.'),
      ]),
      line(const Bunny(0), [
        const TextSpan(text: 'Every burrow must link up into '),
        b('one network'),
        const TextSpan(text: ', so any bunny can hop to any other.'),
      ]),
      line(LineIcon('grid', color: p.ink, size: 34), [
        b('Drag'),
        const TextSpan(text: ' from a burrow toward a neighbor, or '),
        b('tap'),
        const TextSpan(text: ' two burrows, or tap the gap between them. '),
        const TextSpan(text: 'Once adds a bridge, twice makes it double, a third time takes it down.'),
      ]),
      line(const HeartIcon(size: 34), [const TextSpan(text: 'Each puzzle has one answer, found by logic alone.')]),
      Btn('Got it', hot: true, onTap: g.close),
    ],
  );
}

Widget winSheet(BuildContext c, Game g) {
  final s = g.s!;
  return SheetCard(
    center: true,
    children: [
      const Bob(6, size: 130, seconds: 1.6),
      h2(c, 'Puzzle solved!', align: TextAlign.center),
      Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 6,
        children: [
          Pill(dark: true, child: Text(g.modeLabel)),
          Pill(child: Text('${sizeName(s.size)} ${diffNames[s.d]}')),
          Pill(child: Text(fmt(s.time))),
        ],
      ),
      stat(c, g.winBest, align: TextAlign.center),
      if (g.unlock.isNotEmpty) Text(g.unlock, textAlign: TextAlign.center, style: fredoka(18, accent)),
      SizedBox(
        width: double.infinity,
        child: Btn(g.nextLabel, hot: true, onTap: g.next),
      ),
      SizedBox(
        width: double.infinity,
        child: pair(
          c,
          Btn('More puzzles', onTap: () => g.open(Sheet.menu)),
          Builder(
            builder: (bc) {
              return Btn(
                'Share',
                onTap: () {
                  g.click();
                  final box = bc.findRenderObject() as RenderBox?;
                  SharePlus.instance.share(
                    ShareParams(
                      text: '${g.shareText}\n$siteUrl',
                      sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    ],
  );
}

class StatsSheet extends StatefulWidget {
  final Game g;
  const StatsSheet(this.g, {super.key});
  @override
  State<StatsSheet> createState() => _StatsSheetState();
}

class _StatsSheetState extends State<StatsSheet> {
  bool armed = false;
  @override
  Widget build(BuildContext c) {
    final g = widget.g, p = Pal.of(c), pr = g.p;
    Widget tile(int v, String l) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(color: p.surf, borderRadius: BorderRadius.circular(14)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$v', style: fredoka(MediaQuery.sizeOf(c).width < 400 ? 22 : 28, p.ink, height: 1.25)),
          Text(l, style: nunito(13, p.soft, weight: 700)),
        ],
      ),
    );
    final cellStyle = nunito(15, p.ink, weight: 400).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final headStyle = nunito(13, p.soft, weight: 800);
    Widget td(String t, TextStyle st, {bool left = false}) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: Text(t, textAlign: left ? TextAlign.left : TextAlign.right, style: st),
    );
    final border = BoxDecoration(
      border: Border(bottom: BorderSide(color: p.ink.withValues(alpha: .15))),
    );
    return SheetCard(
      children: [
        h2(c, 'Your progress'),
        LayoutBuilder(
          builder: (context, box) {
            final w = (box.maxWidth - 8) / 2;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SizedBox(width: w, child: tile(pr.level - 1, 'levels cleared')),
                SizedBox(width: w, child: tile(pr.wins, 'puzzles solved')),
                SizedBox(width: w, child: tile(pr.streak, 'day daily streak')),
                SizedBox(width: w, child: tile(pr.bridges, 'bridges built')),
              ],
            );
          },
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            h3(c, 'Best times'),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 300),
                child: Table(
                  defaultColumnWidth: const IntrinsicColumnWidth(flex: 1),
                  children: [
                    TableRow(
                      decoration: border,
                      children: [td('Board', headStyle, left: true), for (final d in diffNames) td(d, headStyle)],
                    ),
                    for (var n = 0; n < sizes.length; n++)
                      TableRow(
                        decoration: border,
                        children: [
                          td(sizeName(n), cellStyle, left: true),
                          for (var d = 0; d < 3; d++)
                            td(pr.best['$n-$d'] != null ? fmt(pr.best['$n-$d']!) : '–', cellStyle),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            h3(c, 'Bunny friends'),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: stat(c, 'How many burrows each bunny has filled with bridges.', weight: 400),
            ),
            Wrap(
              spacing: 4,
              runSpacing: 8,
              children: [
                for (var k = 0; k < 8; k++)
                  SizedBox(
                    width: 66,
                    child: Column(
                      children: [
                        Bunny(k, size: 40),
                        const SizedBox(height: 2),
                        Text(
                          bunnies[k].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: nunito(12, p.soft, weight: 800, height: 1.25),
                        ),
                        Text('${pr.friends[k]}', style: nunito(12, p.soft, weight: 800, height: 1.25)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
        stat(
          c,
          'Progress is saved only on this device. No account, nothing sent anywhere, nothing about you is collected.',
          weight: 400,
        ),
        pair(
          c,
          Btn(
            armed ? 'Tap again to erase everything' : 'Reset progress',
            onTap: () {
              if (!armed) {
                setState(() => armed = true);
                return;
              }
              setState(() => armed = false);
              g.resetProgress();
            },
          ),
          Btn(
            'Back to puzzle',
            hot: true,
            onTap: () {
              g.click();
              g.close();
            },
          ),
        ),
      ],
    );
  }
}

class DrawerPanel extends StatelessWidget {
  final Game g;
  const DrawerPanel(this.g, {super.key});
  @override
  Widget build(BuildContext c) {
    final p = Pal.of(c);
    final w = MediaQuery.sizeOf(c).width;
    Widget item(String icon, String title, VoidCallback onTap, {String? sub}) => Press(
      onTap: onTap,
      color: p.surf,
      shadow: p.line,
      minHeight: 52,
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      child: Row(
        children: [
          LineIcon(icon, color: p.ink),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: fredoka(17, p.ink)),
                if (sub != null) Text(sub, style: nunito(13, p.soft, weight: 700, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
    Widget link(String text, String page) => Semantics(
      link: true,
      child: GestureDetector(
        onTap: () => openLink(page),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Text(
            text,
            style: nunito(
              13,
              p.soft,
              weight: 800,
            ).copyWith(decoration: TextDecoration.underline, decorationColor: p.soft),
          ),
        ),
      ),
    );
    final pad = MediaQuery.paddingOf(c);
    return Container(
      width: w * .88 < 340 ? w * .88 : 340,
      decoration: BoxDecoration(
        color: p.panel,
        border: Border(
          left: BorderSide(color: p.line, width: 4),
          top: BorderSide(color: p.line, width: 4),
        ),
        borderRadius: const BorderRadius.only(topLeft: Radius.circular(18)),
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.only(topLeft: Radius.circular(14)),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 14, 16 + pad.right, 16 + pad.bottom),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Semantics(header: true, child: Text('Menu', style: fredoka(26, p.ink, height: 1.15))),
                  ),
                  IcoBtn(
                    'close',
                    label: 'Close menu',
                    onTap: () {
                      g.click();
                      g.close();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 10),
              item('grid', 'New puzzle', () {
                g.click();
                g.open(Sheet.menu);
              }, sub: 'Levels, daily puzzle, free play'),
              const SizedBox(height: 8),
              item('restart', 'Restart this puzzle', g.restart),
              const SizedBox(height: 8),
              item('help', 'How to play', () {
                g.click();
                g.open(Sheet.how);
              }),
              const SizedBox(height: 8),
              item('stats', 'Your progress', () {
                g.click();
                g.open(Sheet.stats);
              }),
              const SizedBox(height: 16),
              Text('Settings', style: nunito(15, p.soft, weight: 700)),
              const SizedBox(height: 8),
              Toggle(
                'Bunny math',
                'Burrows count down the bridges they still need.',
                value: g.o.countdown,
                onChanged: (v) => g.setOption('countdown', v),
              ),
              const SizedBox(height: 8),
              Toggle('Music', 'Calm background tunes.', value: g.o.music, onChanged: (v) => g.setOption('music', v)),
              const SizedBox(height: 8),
              Toggle(
                'Sound effects',
                'Boops, pops and happy hops.',
                value: g.o.sfx,
                onChanged: (v) => g.setOption('sfx', v),
              ),
              const SizedBox(height: 16),
              Text('No ads, no tracking.', style: nunito(13, p.soft, weight: 700)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [link('Privacy policy', 'privacy.html'), link('Terms of service', 'terms.html')],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
