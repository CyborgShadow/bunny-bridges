import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../art.dart';
import '../engine.dart';
import '../game.dart';
import 'theme.dart';

const _wood = Color(0xFFC98A4B), _woodLight = Color(0xFFE2AE72), _bad = Color(0xFFFF1F4B);

class BoardView extends StatefulWidget {
  final Game g;
  const BoardView(this.g, {super.key});
  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> {
  int wiggle = -1, wigglePulse = 0;
  Timer? _idle;
  final _rnd = math.Random();
  int? _drag;
  Offset _dragAt = Offset.zero;

  @override
  void initState() {
    super.initState();
    _idle = Timer.periodic(const Duration(milliseconds: 3200), (_) {
      final s = widget.g.s;
      if (s == null || s.done || !widget.g.appActive) return;
      final full = [
        for (var i = 0; i < s.board.isl.length; i++)
          if (s.count(i) == s.board.isl[i].need) i,
      ];
      if (full.isEmpty) return;
      setState(() {
        wiggle = full[_rnd.nextInt(full.length)];
        wigglePulse++;
      });
    });
  }

  @override
  void dispose() {
    _idle?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g, s = g.s!, b = s.board;
    final pal = Pal.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        // turn the board sideways when the space is wider than tall
        final flip = box.maxWidth > box.maxHeight * 1.05 && b.h > b.w;
        final cols = flip ? b.h : b.w, rows = flip ? b.w : b.h;
        const border = 4.0;
        final cell = math.min((box.maxWidth - border * 2) / cols, (box.maxHeight - border * 2) / rows);
        final bw = cell * cols + border * 2, bh = cell * rows + border * 2;
        Offset at(int i) {
          final x = b.isl[i];
          final dc = flip ? x.r : x.c, dr = flip ? x.c : x.r;
          return Offset(border + (dc + .5) * cell, border + (dr + .5) * cell);
        }

        (double, double) toDisplay(int dr, int dc) =>
            flip ? (dr.toDouble(), dc.toDouble()) : (dc.toDouble(), dr.toDouble());
        final rad = cell * .42;

        int? islandAt(Offset p) {
          int? best;
          var bd = cell * .55;
          for (var i = 0; i < b.isl.length; i++) {
            final d = (at(i) - p).distance;
            if (d < bd) {
              bd = d;
              best = i;
            }
          }
          return best;
        }

        int? edgeAt(Offset p) {
          int? best;
          var bd = cell * .45;
          for (var e = 0; e < b.edges.length; e++) {
            final p1 = at(b.edges[e].a), p2 = at(b.edges[e].b);
            final horiz = (p1.dy - p2.dy).abs() < 1;
            final along = horiz ? p.dx : p.dy, across = horiz ? p.dy : p.dx;
            final lo = horiz ? math.min(p1.dx, p2.dx) : math.min(p1.dy, p2.dy);
            final hi = horiz ? math.max(p1.dx, p2.dx) : math.max(p1.dy, p2.dy);
            if (along < lo + rad * .8 || along > hi - rad * .8) continue;
            var d = (across - (horiz ? p1.dy : p1.dx)).abs();
            if (s.v[e] > 0) d -= cell * .1; // prefer a bridge that is already there
            if (d < bd) {
              bd = d;
              best = e;
            }
          }
          return best;
        }

        final ended = <int>{};
        for (final f in g.fx) {
          if (f.kind == 'block') ended.add(f.target);
        }

        final kids = <Widget>[
          Positioned.fill(
            child: CustomPaint(
              painter: _PondPainter(
                cols: cols,
                rows: rows,
                cell: cell,
                border: border,
                pond: pondOf(context),
                deep: pondDeepOf(context),
                line: pal.line,
                at: at,
                b: b,
                v: s.v,
                rad: rad,
                sel: g.sel,
                hl: g.hlEdges,
                blocked: ended,
              ),
            ),
          ),
        ];
        for (var i = 0; i < b.isl.length; i++) {
          final c = at(i);
          final d = rad * 2;
          kids.add(
            Positioned(
              left: c.dx - d / 2,
              top: c.dy - d / 2,
              width: d,
              height: d,
              child: _Burrow(
                key: ValueKey('b$i-${s.hashCode}'),
                need: b.isl[i].need,
                have: s.count(i),
                countdown: g.o.countdown,
                selected: g.sel == i,
                lit: g.hlIslands.contains(i),
                wiggle: wiggle == i ? wigglePulse : 0,
                hop: s.done ? g.winPulse : 0,
                hopDelay: ((c.dx + c.dy) / cell * 45).round(),
              ),
            ),
          );
        }
        for (final f in g.fx) {
          if (f.kind != 'pop' || f.target >= b.isl.length) continue;
          final c = at(f.target);
          kids.add(
            Positioned(
              key: ValueKey('fx${f.id}'),
              left: c.dx - cell * 1.2,
              top: c.dy - cell * 1.2,
              width: cell * 2.4,
              height: cell * 2.4,
              child: IgnorePointer(child: _Burst(color: burrowColors[b.isl[f.target].need - 1])),
            ),
          );
        }

        final board = SizedBox(
          width: bw,
          height: bh,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) {
              final i = islandAt(d.localPosition);
              if (i != null) {
                g.tapIsland(i);
                return;
              }
              final e = edgeAt(d.localPosition);
              if (e != null) {
                g.cycle(e);
              } else {
                g.clearSelection();
              }
            },
            onPanStart: (d) {
              _drag = islandAt(d.localPosition);
              _dragAt = d.localPosition;
            },
            onPanUpdate: (d) {
              final i = _drag;
              if (i == null) return;
              final delta = d.localPosition - _dragAt;
              if (delta.distance < cell * .45) return;
              _drag = null;
              g.dragFrom(i, delta.dx, delta.dy, toDisplay);
            },
            onPanEnd: (_) => _drag = null,
            onPanCancel: () => _drag = null,
            child: Stack(clipBehavior: Clip.none, children: kids),
          ),
        );
        return Semantics(
          label: 'Puzzle board. ${s.happy} of ${b.isl.length} burrows have the right number of bridges.',
          child: Center(child: board),
        );
      },
    );
  }
}

class _PondPainter extends CustomPainter {
  final int cols, rows;
  final double cell, border, rad;
  final Color pond, deep, line;
  final Offset Function(int) at;
  final Board b;
  final List<int> v, hl;
  final int sel;
  final Set<int> blocked;
  _PondPainter({
    required this.cols,
    required this.rows,
    required this.cell,
    required this.border,
    required this.pond,
    required this.deep,
    required this.line,
    required this.at,
    required this.b,
    required this.v,
    required this.rad,
    required this.sel,
    required this.hl,
    required this.blocked,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(math.min(22, cell * .6)));
    canvas.drawRRect(r.shift(const Offset(0, 5)), Paint()..color = line);
    canvas.drawRRect(r, Paint()..color = pond);
    // soft ripples
    final ripple = Paint()
      ..color = deep
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, cell * .05)
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.clipRRect(r);
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final cx = border + (x + .5) * cell, cy = border + (y + .5) * cell;
        if ((x * 7 + y * 3) % 5 == 0) {
          canvas.drawArc(
            Rect.fromCenter(center: Offset(cx, cy + cell * .1), width: cell * .5, height: cell * .22),
            math.pi * 1.1,
            math.pi * .8,
            false,
            ripple,
          );
        } else {
          canvas.drawCircle(Offset(cx, cy), math.max(1.2, cell * .045), Paint()..color = const Color(0x40FFFFFF));
        }
      }
    }
    canvas.restore();
    canvas.drawRRect(
      r,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // guides from the selected burrow
    if (sel >= 0) {
      final gp = Paint()
        ..color = const Color(0xCCFFFFFF)
        ..strokeWidth = math.max(2, cell * .06)
        ..strokeCap = StrokeCap.round;
      for (final e in b.inc[sel]) {
        final p1 = at(sel), p2 = at(b.other(e, sel));
        final dir = (p2 - p1) / (p2 - p1).distance;
        final len = (p2 - p1).distance - rad * 2;
        for (var t = 0.0; t < len; t += cell * .3) {
          final a = p1 + dir * (rad + t);
          canvas.drawLine(a, a + dir * math.min(cell * .12, len - t), gp);
        }
      }
    }

    for (var e = 0; e < b.edges.length; e++) {
      final lit = hl.contains(e), bad = blocked.contains(e);
      if (v[e] == 0 && !lit) continue;
      final p1 = at(b.edges[e].a), p2 = at(b.edges[e].b);
      final dir = (p2 - p1) / (p2 - p1).distance;
      final nrm = Offset(-dir.dy, dir.dx);
      final a = p1 + dir * rad * .9, z = p2 - dir * rad * .9;
      if (lit || bad) {
        canvas.drawLine(
          a,
          z,
          Paint()
            ..color = (bad ? _bad : accent).withValues(alpha: .55)
            ..strokeWidth = cell * (v[e] == 2 ? .62 : .44)
            ..strokeCap = StrokeCap.round,
        );
      }
      if (v[e] == 0) continue;
      final offs = v[e] == 1 ? [0.0] : [-cell * .12, cell * .12];
      final th = v[e] == 1 ? cell * .2 : cell * .15;
      for (final o in offs) {
        final s1 = a + nrm * o, s2 = z + nrm * o;
        canvas.drawLine(
          s1,
          s2,
          Paint()
            ..color = line
            ..strokeWidth = th + 3
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          s1,
          s2,
          Paint()
            ..color = _wood
            ..strokeWidth = th
            ..strokeCap = StrokeCap.round,
        );
        // planks
        final len = (s2 - s1).distance;
        final pk = Paint()
          ..color = _woodLight
          ..strokeWidth = math.max(1, cell * .035);
        for (var t = cell * .18; t < len - cell * .08; t += cell * .2) {
          final m = s1 + dir * t;
          canvas.drawLine(m - nrm * th * .32, m + nrm * th * .32, pk);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PondPainter o) => true;
}

/// One burrow. Its bunny pops out once it has exactly the right number of bridges.
class _Burrow extends StatefulWidget {
  final int need, have;
  final bool countdown, selected, lit;
  final int wiggle, hop, hopDelay;
  const _Burrow({
    super.key,
    required this.need,
    required this.have,
    required this.countdown,
    required this.selected,
    required this.lit,
    required this.wiggle,
    required this.hop,
    required this.hopDelay,
  });
  @override
  State<_Burrow> createState() => _BurrowState();
}

class _BurrowState extends State<_Burrow> with TickerProviderStateMixin {
  late final pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  late final shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  late final hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: 1);

  @override
  void didUpdateWidget(covariant _Burrow old) {
    super.didUpdateWidget(old);
    final full = widget.have == widget.need, wasFull = old.have == old.need;
    if (full && !wasFull) pop.forward(from: 0);
    if (widget.have > widget.need && old.have <= old.need) shake.forward(from: 0);
    if (widget.wiggle != old.wiggle && widget.wiggle > 0) shake.forward(from: 0);
    if (widget.hop != old.hop && widget.hop > 0) {
      Future.delayed(Duration(milliseconds: widget.hopDelay), () {
        if (mounted) hop.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    pop.dispose();
    shake.dispose();
    hop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final full = w.have == w.need, over = w.have > w.need;
    final color = burrowColors[w.need - 1];
    final pal = Pal.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final d = box.maxWidth;
        final shown = w.countdown ? w.need - w.have : w.need;
        final ring = w.selected || w.lit
            ? accent
            : over
            ? _bad
            : pal.line;
        final ringW = w.selected || w.lit || over ? math.max(3.0, d * .09) : math.max(2.0, d * .06);
        Widget body;
        if (full) {
          body = Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned.fill(child: Bunny(w.need - 1)),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: ring, width: ringW),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: -d * .1,
                bottom: -d * .1,
                width: d * .44,
                height: d * .44,
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2A1442),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFFFFFFF), width: math.max(1.5, d * .04)),
                  ),
                  child: w.countdown
                      ? LineIcon('check', color: const Color(0xFFFFFFFF), size: d * .28, stroke: 3.6)
                      : Text(
                          '${w.need}',
                          textScaler: TextScaler.noScaling,
                          style: fredoka(d * .26, const Color(0xFFFFFFFF), weight: 700, height: 1),
                        ),
                ),
              ),
            ],
          );
        } else {
          final dark = w.need == 3;
          body = Stack(
            clipBehavior: Clip.none,
            children: [
              // ears peeking out of the burrow
              Positioned(
                left: 0,
                right: 0,
                top: -d * .3,
                height: d * .5,
                child: CustomPaint(painter: _Ears(bunnyFur[w.need - 1], bunnyInner[w.need - 1], pal.line)),
              ),
              Positioned.fill(
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    border: Border.all(color: ring, width: ringW),
                    boxShadow: [BoxShadow(color: pal.line.withValues(alpha: .35), offset: Offset(0, d * .06))],
                  ),
                  child: Text(
                    '$shown',
                    textScaler: TextScaler.noScaling,
                    style: fredoka(
                      d * .56,
                      dark ? const Color(0xFF2A1442) : const Color(0xFFFFFFFF),
                      weight: 700,
                      height: 1,
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        return Semantics(
          button: true,
          label:
              'Burrow ${w.need}, ${w.have} bridge${w.have == 1 ? '' : 's'}${full
                  ? ', complete'
                  : over
                  ? ', too many'
                  : ''}',
          excludeSemantics: true,
          child: AnimatedBuilder(
            animation: Listenable.merge([pop, shake, hop]),
            child: body,
            builder: (_, child) {
              final pt = pop.value;
              final scale = pt >= 1 ? 1.0 : (pt < .5 ? .6 + pt * .9 : 1.05 - (pt - .5) * .1);
              final st = shake.value;
              final dx = st >= 1 ? 0.0 : math.sin(st * math.pi * 4) * d * .06 * (1 - st);
              final ht = hop.value;
              final dy = ht >= 1 ? 0.0 : -math.sin(ht * math.pi) * d * .35;
              return Transform.translate(
                offset: Offset(dx, dy),
                child: Transform.scale(scale: scale, child: child),
              );
            },
          ),
        );
      },
    );
  }
}

class _Ears extends CustomPainter {
  final Color fur, inner, line;
  _Ears(this.fur, this.inner, this.line);
  @override
  void paint(Canvas canvas, Size s) {
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(s.width / 2 + side * s.width * .17, s.height * .62);
      canvas.rotate(side * .22);
      final outer = Rect.fromCenter(center: Offset.zero, width: s.width * .2, height: s.height * .95);
      canvas.drawOval(outer.inflate(1.5), Paint()..color = line);
      canvas.drawOval(outer, Paint()..color = fur);
      canvas.drawOval(
        Rect.fromCenter(center: Offset(0, s.height * .05), width: s.width * .09, height: s.height * .65),
        Paint()..color = inner,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _Ears o) => o.fur != fur || o.line != line;
}

/// Little hearts flying out of a burrow when its bunny pops up.
class _Burst extends StatefulWidget {
  final Color color;
  const _Burst({required this.color});
  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 750))..forward();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return const SizedBox();
    return LayoutBuilder(
      builder: (context, box) {
        final r = box.maxWidth / 2;
        return AnimatedBuilder(
          animation: c,
          builder: (_, _) {
            final t = Curves.easeOut.transform(c.value);
            return Stack(
              children: [
                for (var k = 0; k < 6; k++)
                  Positioned(
                    left: r + math.cos(k * math.pi / 3 - math.pi / 2) * r * .9 * t - r * .14,
                    top: r + math.sin(k * math.pi / 3 - math.pi / 2) * r * .9 * t - r * .14,
                    child: Opacity(
                      opacity: 1 - c.value,
                      child: HeartIcon(size: r * .28),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}
