import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../art.dart';
import '../engine.dart';
import '../game.dart';
import '../platform/platform.dart';
import 'theme.dart';

const _plank = Color(0xFFD9A066), _plankAlt = Color(0xFFE8B77E), _rail = Color(0xFF8A5528), _bad = Color(0xFFFF1F4B);

/// A bridge being built or taken down.
class _Anim {
  final int from, to, src, start;
  const _Anim(this.from, this.to, this.src, this.start);
}

/// Animation clock: milliseconds since the board's ticker started. It follows frame
/// time, so it also runs correctly under the test clock.
int _clock = 0;
int _now() => _clock;

class BoardView extends StatefulWidget {
  final Game g;
  const BoardView(this.g, {super.key});
  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> with SingleTickerProviderStateMixin {
  int wiggle = -1, wigglePulse = 0;
  Timer? _idle;
  final _rnd = math.Random();

  // finger on a burrow
  int? _press;
  Offset _pressAt = Offset.zero, _finger = Offset.zero;
  bool _dragging = false;
  int? _target; // edge the drag points at

  // bridge animations
  PuzzleState? _seen;
  List<int> _shown = [];
  final Map<int, _Anim> _anims = {};
  final _frame = ValueNotifier<int>(0);
  late final Ticker _ticker = createTicker((elapsed) {
    _clock = elapsed.inMilliseconds;
    final t = _clock;
    final before = _anims.length;
    _anims.removeWhere((_, a) => t - a.start > growMs + 40);
    _frame.value++;
    if (_anims.length != before) setState(() {}); // let burrows catch up with arrived bridges
    if (_anims.isEmpty) _ticker.stop();
  });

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
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _track(PuzzleState s, bool reduce) {
    if (!identical(s, _seen) || _shown.length != s.v.length) {
      _seen = s;
      _shown = List.of(s.v);
      _anims.clear();
      return;
    }
    // a stopped ticker restarts from zero
    final t = _ticker.isActive ? _clock : 0;
    if (!_ticker.isActive) _clock = 0;
    for (var e = 0; e < s.v.length; e++) {
      if (s.v[e] == _shown[e]) continue;
      final ed = s.board.edges[e];
      final src = widget.g.buildFrom == ed.b ? ed.b : ed.a;
      if (!reduce) _anims[e] = _Anim(_shown[e], s.v[e], src, t);
      _shown[e] = s.v[e];
    }
    if (_anims.isNotEmpty && !_ticker.isActive) _ticker.start();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.g, s = g.s!, b = s.board;
    final pal = Pal.of(context);
    final reduce = MediaQuery.disableAnimationsOf(context);
    _track(s, reduce);
    return LayoutBuilder(
      builder: (context, box) {
        // turn the board sideways when the space is wider than tall
        final flip = box.maxWidth > box.maxHeight * 1.05 && b.h > b.w;
        final cols = flip ? b.h : b.w, rows = flip ? b.w : b.h;
        const border = 5.0;
        // a little extra room at the top so the first row's ears stay inside the pond
        final cell = math.min((box.maxWidth - border * 2) / cols, (box.maxHeight - border * 2) / (rows + .32));
        final top = border + cell * .32;
        final bw = cell * cols + border * 2, bh = cell * rows + top + border;
        Offset at(int i) {
          final x = b.isl[i];
          final dc = flip ? x.r : x.c, dr = flip ? x.c : x.r;
          return Offset(border + (dc + .5) * cell, top + (dr + .5) * cell);
        }

        final rad = cell * .4;

        int? islandAt(Offset p, [double reach = .55]) {
          int? best;
          var bd = cell * reach;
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

        // which neighbor the finger is pointing at while dragging from a burrow
        int? aim(int i, Offset finger) {
          final o = at(i), v = finger - o;
          if (v.distance < cell * .35) return null;
          final over = islandAt(finger, .5);
          if (over != null && over != i) return b.edgeBetween(i, over);
          int? best;
          var bestDot = .75;
          for (final e in b.inc[i]) {
            final d = at(b.other(e, i)) - o;
            final dot = (d.dx * v.dx + d.dy * v.dy) / (d.distance * v.distance);
            if (dot > bestDot) {
              bestDot = dot;
              best = e;
            }
          }
          return best;
        }

        final blocked = <int>{
          for (final f in g.fx)
            if (f.kind == 'block') f.target,
        };
        final pressed = _press;
        final targetEdge = _dragging ? _target : null;
        final targetIsland = targetEdge == null || pressed == null ? null : b.other(targetEdge, pressed);
        // burrows that can be reached from the pressed or selected one
        final from = pressed ?? (g.sel >= 0 ? g.sel : null);
        final reachable = <int>{
          if (from != null)
            for (final e in b.inc[from]) b.other(e, from),
        };

        // a burrow counts a bridge only once it has finished building
        final t0 = _now();
        int shownCount(int i) {
          var c = 0;
          for (final e in b.inc[i]) {
            final a = _anims[e];
            c += a != null && a.to > a.from && t0 - a.start < growMs ? a.from : s.v[e];
          }
          return c;
        }

        final kids = <Widget>[
          Positioned.fill(
            child: CustomPaint(
              painter: _PondPainter(
                cols: cols,
                rows: rows,
                cell: cell,
                border: border,
                top: top,
                pond: pondOf(context),
                deep: pondDeepOf(context),
                line: pal.line,
                ghostInk: pal.ink,
                at: at,
                b: b,
                v: s.v,
                rad: rad,
                guideFrom: _dragging ? null : (g.sel >= 0 ? g.sel : null),
                hl: g.hlEdges,
                blocked: blocked,
                anims: _anims,
                frame: _frame,
                drag: _dragging && pressed != null ? (pressed, _finger, targetEdge) : null,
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
                have: shownCount(i),
                countdown: g.o.countdown,
                selected: g.sel == i || pressed == i,
                lit: g.hlIslands.contains(i),
                target: targetIsland == i,
                reachable: reachable.contains(i) && targetIsland != i,
                pressed: pressed == i,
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
              child: const IgnorePointer(child: _Burst()),
            ),
          );
        }

        void endPress() {
          if (_press == null && !_dragging) return;
          setState(() {
            _press = null;
            _dragging = false;
            _target = null;
          });
        }

        final board = SizedBox(
          width: bw,
          height: bh,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) {
              final i = islandAt(d.localPosition);
              if (i != null && g.playable) {
                buzz('tap');
                setState(() => _press = i);
              }
            },
            onTapCancel: () {
              if (!_dragging) endPress();
            },
            onTapUp: (d) {
              endPress();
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
            onPanDown: (d) => _pressAt = d.localPosition,
            onPanStart: (d) {
              final i = islandAt(_pressAt);
              if (i == null || !g.playable) return;
              g.clearSelection();
              setState(() {
                _press = i;
                _dragging = true;
                _finger = d.localPosition;
                _target = aim(i, _finger);
              });
            },
            onPanUpdate: (d) {
              final i = _press;
              if (!_dragging || i == null) return;
              final t = aim(i, d.localPosition);
              if (t != _target && t != null) buzz('tap');
              setState(() {
                _finger = d.localPosition;
                _target = t;
              });
            },
            onPanEnd: (_) {
              final i = _press, e = _target;
              final was = _dragging;
              endPress();
              if (was && i != null && e != null) g.cycle(e, from: i);
            },
            onPanCancel: endPress,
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
  final double cell, border, top, rad;
  final Color pond, deep, line;
  final Offset Function(int) at;
  final Board b;
  final List<int> v, hl;
  final int? guideFrom;
  final Set<int> blocked;
  final Map<int, _Anim> anims;
  final (int, Offset, int?)? drag;
  final Color ghostInk;
  _PondPainter({
    required this.ghostInk,
    required this.cols,
    required this.rows,
    required this.cell,
    required this.border,
    required this.top,
    required this.pond,
    required this.deep,
    required this.line,
    required this.at,
    required this.b,
    required this.v,
    required this.rad,
    required this.guideFrom,
    required this.hl,
    required this.blocked,
    required this.anims,
    required ValueNotifier<int> frame,
    required this.drag,
  }) : super(repaint: frame);

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(math.min(24, cell * .6)));
    canvas.drawRRect(r.shift(const Offset(0, 5)), Paint()..color = line);
    canvas.drawRRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [pond, deep],
        ).createShader(Offset.zero & size),
    );
    // a soft dot where each burrow could sit
    final dot = Paint()..color = const Color(0x38FFFFFF);
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        canvas.drawCircle(Offset(border + (x + .5) * cell, top + (y + .5) * cell), math.max(1.2, cell * .04), dot);
      }
    }
    canvas.drawRRect(
      r,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );

    // dotted guides from the selected burrow
    final gf = guideFrom;
    if (gf != null) {
      final gp = Paint()
        ..color = const Color(0xCCFFFFFF)
        ..strokeWidth = math.max(2, cell * .06)
        ..strokeCap = StrokeCap.round;
      for (final e in b.inc[gf]) {
        final p1 = at(gf), p2 = at(b.other(e, gf));
        final dir = (p2 - p1) / (p2 - p1).distance;
        final len = (p2 - p1).distance - rad * 2;
        for (var t = 0.0; t < len; t += cell * .3) {
          final a = p1 + dir * (rad + t);
          canvas.drawLine(a, a + dir * math.min(cell * .12, len - t), gp);
        }
      }
    }

    final now = _now();
    for (var e = 0; e < b.edges.length; e++) {
      final lit = hl.contains(e), bad = blocked.contains(e);
      final an = anims[e];
      final p = an == null ? 1.0 : ((now - an.start) / growMs).clamp(0.0, 1.0);
      if (v[e] == 0 && !lit && an == null) continue;
      final ed = b.edges[e];
      final src = an?.src ?? ed.a;
      final p1 = at(src), p2 = at(src == ed.a ? ed.b : ed.a);
      final dir = (p2 - p1) / (p2 - p1).distance;
      final a = p1 + dir * rad * .85, z = p2 - dir * rad * .85;
      if (lit || bad) {
        canvas.drawLine(
          a,
          z,
          Paint()
            ..color = (bad ? _bad : accent).withValues(alpha: .55)
            ..strokeWidth = cell * (v[e] == 2 ? .66 : .48)
            ..strokeCap = StrokeCap.round,
        );
      }
      if (an == null) {
        _bridge(canvas, a, z, v[e], 1, 1);
      } else if (an.to > an.from) {
        // building: lanes already there stay, the new one grows from the source burrow
        final k = Curves.easeOut.transform(p);
        if (an.from == 1 && an.to == 2) {
          _lane(canvas, a, z, -cell * .12, cell * .15, 1, 1);
          _lane(canvas, a, z, cell * .12, cell * .15, k, 1);
        } else {
          _bridge(canvas, a, z, an.to, k, 1);
        }
      } else {
        // taking down: the old bridge fades away
        final k = 1 - Curves.easeIn.transform(p);
        _bridge(canvas, a, z, an.from, 1, k);
        if (an.to == 1) _bridge(canvas, a, z, 1, 1, 1 - k);
      }
    }

    // the bridge being dragged out
    final dg = drag;
    if (dg != null) {
      final (i, finger, target) = dg;
      final o = at(i);
      if (target != null) {
        final j = b.other(target, i);
        final p2 = at(j);
        final dir = (p2 - o) / (p2 - o).distance;
        final a = o + dir * rad * .85, z = p2 - dir * rad * .85;
        final next = v[target] == 2 ? 0 : v[target] + 1;
        final crossing = next > 0 && b.cross[target].any((f) => v[f] > 0);
        // the ghost bridge follows the finger along the way
        final reach = ((finger - o).dx * dir.dx + (finger - o).dy * dir.dy).clamp(rad, (p2 - o).distance - rad * .85);
        canvas.drawLine(
          a,
          z,
          Paint()
            ..color = (crossing ? _bad : const Color(0xFFFFFFFF)).withValues(alpha: .45)
            ..strokeWidth = cell * .5
            ..strokeCap = StrokeCap.round,
        );
        if (next == 0) {
          // letting go here takes the bridges down: show them faded
          _bridge(canvas, a, z, v[target], 1, .35);
        } else {
          final ghost = Paint()
            ..color = crossing ? _bad : ghostInk
            ..strokeWidth = math.max(2.5, cell * .07)
            ..strokeCap = StrokeCap.round;
          final offs = next == 1 ? [0.0] : [-cell * .12, cell * .12];
          final nrm = Offset(-dir.dy, dir.dx);
          if (next == 2) _bridge(canvas, a, z, 1, 1, .5);
          for (final off in offs) {
            for (var t = rad * .85; t < reach; t += cell * .22) {
              canvas.drawLine(o + dir * t + nrm * off, o + dir * math.min(t + cell * .12, reach) + nrm * off, ghost);
            }
          }
          canvas.drawCircle(o + dir * reach, cell * .09, Paint()..color = crossing ? _bad : ghostInk);
        }
      } else {
        // pointing nowhere yet: a short stretchy line toward the finger
        final d = finger - o;
        if (d.distance > rad) {
          final dir = d / d.distance;
          canvas.drawLine(
            o + dir * rad,
            o + dir * math.min(d.distance, cell * .9),
            Paint()
              ..color = const Color(0x99FFFFFF)
              ..strokeWidth = math.max(3, cell * .08)
              ..strokeCap = StrokeCap.round,
          );
        }
      }
    }
  }

  void _bridge(Canvas canvas, Offset a, Offset z, int n, double grow, double alpha) {
    if (n == 1) {
      _lane(canvas, a, z, 0, cell * .21, grow, alpha);
    } else if (n == 2) {
      _lane(canvas, a, z, -cell * .12, cell * .15, grow, alpha);
      _lane(canvas, a, z, cell * .12, cell * .15, grow, alpha);
    }
  }

  /// One plank bridge from [a] toward [z], built [grow] of the way, shifted sideways by [off].
  void _lane(Canvas canvas, Offset a, Offset z, double off, double th, double grow, double alpha) {
    if (grow <= 0 || alpha <= 0) return;
    final full = (z - a).distance;
    final dir = (z - a) / full, nrm = Offset(-dir.dy, dir.dx);
    final len = full * grow;
    final s = a + nrm * off;
    Color c(Color x) => x.withValues(alpha: x.a * alpha);
    canvas.save();
    canvas.translate(s.dx, s.dy);
    canvas.rotate(math.atan2(dir.dy, dir.dx));
    final body = RRect.fromRectAndRadius(Rect.fromLTWH(0, -th / 2, len, th), Radius.circular(th * .3));
    canvas.drawRRect(body.inflate(1.6), Paint()..color = c(const Color(0xFF2A1442)));
    canvas.drawRRect(body, Paint()..color = c(_rail));
    // planks with little gaps between them
    final step = math.max(5.0, cell * .16);
    var k = 0;
    for (var x = step * .15; x < len - 1; x += step, k++) {
      final w = math.min(step * .8, len - x - 1);
      if (w <= 0) break;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, -th * .34, w, th * .68), Radius.circular(th * .12)),
        Paint()..color = c(k.isEven ? _plankAlt : _plank),
      );
    }
    canvas.restore();
    // a little puff of sawdust at the growing tip
    if (grow < 1) {
      canvas.drawCircle(s + dir * len, th * .55 * (1 - grow), Paint()..color = const Color(0xCCFFFFFF));
    }
  }

  @override
  bool shouldRepaint(covariant _PondPainter o) => true;
}

/// One burrow. Its bunny pops out once it has exactly the right number of bridges.
class _Burrow extends StatefulWidget {
  final int need, have;
  final bool countdown, selected, lit, target, reachable, pressed;
  final int wiggle, hop, hopDelay;
  const _Burrow({
    super.key,
    required this.need,
    required this.have,
    required this.countdown,
    required this.selected,
    required this.lit,
    required this.target,
    required this.reachable,
    required this.pressed,
    required this.wiggle,
    required this.hop,
    required this.hopDelay,
  });
  @override
  State<_Burrow> createState() => _BurrowState();
}

class _BurrowState extends State<_Burrow> with TickerProviderStateMixin {
  late final pop = AnimationController(vsync: this, duration: const Duration(milliseconds: 460), value: 1);
  late final bump = AnimationController(vsync: this, duration: const Duration(milliseconds: 260), value: 1);
  late final shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);
  late final hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 520), value: 1);
  late final glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  @override
  void initState() {
    super.initState();
    if (widget.reachable) glow.repeat();
  }

  @override
  void didUpdateWidget(covariant _Burrow old) {
    super.didUpdateWidget(old);
    final full = widget.have == widget.need, wasFull = old.have == old.need;
    if (full && !wasFull) {
      pop.forward(from: 0);
    } else if (widget.have != old.have) {
      bump.forward(from: 0);
    }
    if (widget.have > widget.need && old.have <= old.need) shake.forward(from: 0);
    if (widget.wiggle != old.wiggle && widget.wiggle > 0) shake.forward(from: 0);
    if (widget.hop != old.hop && widget.hop > 0) {
      Future.delayed(Duration(milliseconds: widget.hopDelay), () {
        if (mounted) hop.forward(from: 0);
      });
    }
    if (widget.reachable && !glow.isAnimating) glow.repeat();
    if (!widget.reachable && glow.isAnimating) glow.stop();
  }

  @override
  void dispose() {
    pop.dispose();
    bump.dispose();
    shake.dispose();
    hop.dispose();
    glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final full = w.have == w.need, over = w.have > w.need;
    final color = burrowColors[w.need - 1];
    final reduce = MediaQuery.disableAnimationsOf(context);
    const ink = Color(0xFF2A1442), white = Color(0xFFFFFFFF);
    return LayoutBuilder(
      builder: (context, box) {
        final d = box.maxWidth;
        final shown = w.countdown ? w.need - w.have : w.need;
        final hot = w.selected || w.lit || w.target;
        final ring = hot
            ? accent
            : over
            ? _bad
            : ink;
        final ringW = hot || over ? math.max(3.0, d * .09) : math.max(2.0, d * .065);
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
                bottom: -d * .08,
                width: d * .42,
                height: d * .42,
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ink,
                    shape: BoxShape.circle,
                    border: Border.all(color: white, width: math.max(1.5, d * .045)),
                  ),
                  child: w.countdown
                      ? LineIcon('check', color: white, size: d * .26, stroke: 3.6)
                      : Text(
                          '${w.need}',
                          textScaler: TextScaler.noScaling,
                          style: fredoka(d * .25, white, weight: 700, height: 1),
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
              // a ring of segments around the burrow: one per bridge it needs, filled in as they arrive
              Positioned(
                left: -d * .2,
                top: -d * .2,
                right: -d * .2,
                bottom: -d * .2,
                child: CustomPaint(painter: _Pips(w.need, w.have, ink)),
              ),
              // ears peeking out of the burrow
              Positioned(
                left: 0,
                right: 0,
                top: -d * .34,
                height: d * .6,
                child: CustomPaint(painter: _Ears(bunnyFur[w.need - 1], bunnyInner[w.need - 1], ink)),
              ),
              Positioned.fill(
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: ring, width: ringW),
                    gradient: RadialGradient(
                      center: const Alignment(-.35, -.45),
                      radius: .9,
                      colors: [Color.lerp(color, white, .3)!, color],
                    ),
                    boxShadow: [BoxShadow(color: ink.withValues(alpha: .3), offset: Offset(0, d * .07))],
                  ),
                  child: Text(
                    '$shown',
                    textScaler: TextScaler.noScaling,
                    style: fredoka(d * .54, dark ? ink : white, weight: 700, height: 1).copyWith(
                      shadows: dark ? null : [Shadow(color: ink.withValues(alpha: .35), offset: Offset(0, d * .03))],
                    ),
                  ),
                ),
              ),
            ],
          );
        }
        final halo = w.reachable && !reduce;
        final state = full
            ? ', complete'
            : over
            ? ', too many'
            : '';
        return Semantics(
          button: true,
          label: 'Burrow ${w.need}, ${w.have} bridge${w.have == 1 ? '' : 's'}$state',
          excludeSemantics: true,
          child: AnimatedBuilder(
            animation: Listenable.merge([pop, bump, shake, hop, glow]),
            child: body,
            builder: (_, child) {
              final pt = pop.value;
              var scale = pt >= 1 ? 1.0 : (pt < .45 ? .55 + pt / .45 * .6 : 1.15 - (pt - .45) / .55 * .15);
              final bt = bump.value;
              if (bt < 1) scale *= 1 + math.sin(bt * math.pi) * .1;
              if (w.pressed) scale *= .92;
              if (w.target) scale *= 1.08;
              final st = shake.value;
              final dx = st >= 1 ? 0.0 : math.sin(st * math.pi * 4) * d * .06 * (1 - st);
              final ht = hop.value;
              final dy = ht >= 1 ? 0.0 : -math.sin(ht * math.pi) * d * .35;
              Widget out = Transform.scale(scale: scale, child: child);
              if (halo || w.target) {
                final k = w.target ? .3 : glow.value;
                final grow = d * (.1 + .12 * k);
                out = Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: -grow,
                      top: -grow,
                      right: -grow,
                      bottom: -grow,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: w.target ? white.withValues(alpha: .35) : null,
                          border: Border.all(
                            color: white.withValues(alpha: w.target ? .95 : .9 * (1 - k)),
                            width: math.max(2.5, d * .08),
                          ),
                        ),
                      ),
                    ),
                    out,
                  ],
                );
              }
              return Transform.translate(offset: Offset(dx, dy), child: out);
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
    final stroke = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, s.width * .045);
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(s.width / 2 + side * s.width * .2, s.height * .8);
      canvas.rotate(side * .26);
      final w = s.width * .24, h = s.height * .95;
      final ear = Path()
        ..moveTo(-w / 2, 0)
        ..cubicTo(-w * .66, -h * .55, -w * .34, -h * .98, 0, -h)
        ..cubicTo(w * .34, -h * .98, w * .66, -h * .55, w / 2, 0)
        ..close();
      canvas.drawPath(ear, Paint()..color = fur);
      canvas.drawPath(ear, stroke);
      final iw = w * .44, ih = h * .7;
      final inn = Path()
        ..moveTo(-iw / 2, -h * .12)
        ..cubicTo(-iw * .62, -ih * .62, -iw * .3, -ih, 0, -ih - h * .08)
        ..cubicTo(iw * .3, -ih, iw * .62, -ih * .62, iw / 2, -h * .12)
        ..close();
      canvas.drawPath(inn, Paint()..color = inner);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _Ears o) => o.fur != fur || o.line != line;
}

/// A segmented ring showing how many bridges a burrow has out of how many it needs.
class _Pips extends CustomPainter {
  final int need, have;
  final Color ink;
  _Pips(this.need, this.have, this.ink);
  @override
  void paint(Canvas canvas, Size s) {
    final n = math.max(need, have);
    final c = s.center(Offset.zero);
    final w = s.width * .075;
    final rect = Rect.fromCircle(center: c, radius: s.width / 2 - w / 2 - 1);
    final gap = n == 1 ? 0.0 : .32;
    final seg = (math.pi * 2 - gap * n) / n;
    for (var k = 0; k < n; k++) {
      // start at the top right so the first segments aren't hidden by the ears
      final a0 = -math.pi / 2 + .55 + k * (seg + gap);
      final color = k >= need
          ? _bad
          : k < have
          ? const Color(0xFFFFFFFF)
          : const Color(0x66FFFFFF);
      canvas.drawArc(
        rect,
        a0,
        n == 1 ? math.pi * 2 : seg,
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = n == 1 ? StrokeCap.butt : StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _Pips o) => o.need != need || o.have != have;
}

/// Little hearts flying out of a burrow when its bunny pops up.
class _Burst extends StatefulWidget {
  const _Burst();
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
