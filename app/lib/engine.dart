// Puzzle engine for Bunny Bridges.
//
// The puzzle: burrows sit on a grid, each showing a number. Join them with
// straight bridges, across or down, so that every burrow has exactly its number
// of bridges. At most two bridges join any pair, bridges never cross or pass
// over a burrow, and every burrow ends up linked into one big network.
//
// Puzzles are grown at random (a tree of bridges, plus a few loops), then run
// through a solver that only uses the kinds of reasoning a person would. A
// puzzle is kept only if that solver finishes it, which also proves it has
// exactly one answer. The hardest kind of reasoning it needed is the grade.

import 'dart:math' as math;
import 'dart:typed_data';

const int _m32 = 0xffffffff;

/// 32-bit integer multiply that gives the same answer on native and on the web.
int _imul(int a, int b) {
  a &= _m32;
  b &= _m32;
  final ah = (a >> 16) & 0xffff, al = a & 0xffff;
  final bh = (b >> 16) & 0xffff, bl = b & 0xffff;
  return ((al * bl) + ((((ah * bl) + (al * bh)) & 0xffff) << 16)) & _m32;
}

/// mulberry32: small seeded random numbers, identical on every platform.
double Function() mulberry(int seed) {
  var a = seed & _m32;
  return () {
    a = (a + 0x6D2B79F5) & _m32;
    var t = _imul(a ^ (a >> 15), 1 | a);
    t = ((t + _imul(t ^ (t >> 7), 61 | t)) & _m32) ^ t;
    return ((t ^ (t >> 14)) & _m32) / 4294967296;
  };
}

final math.Random _sysRandom = math.Random();
double _sys() => _sysRandom.nextDouble();

class Island {
  final int r, c, need;
  const Island(this.r, this.c, this.need);
}

/// A pair of burrows that can see each other along a row or column.
/// [a] is the left or top one.
class Edge {
  final int a, b;
  final bool horiz;
  const Edge(this.a, this.b, this.horiz);
}

class Board {
  final int w, h;
  final List<Island> isl;
  final List<Edge> edges = [];
  late final List<List<int>> inc; // edges at each island
  late final List<List<int>> cross; // edges each edge would cross
  final Map<int, int> _pair = {};

  Board(this.w, this.h, this.isl) {
    final at = Int32List(w * h)..fillRange(0, w * h, -1);
    for (var i = 0; i < isl.length; i++) {
      at[isl[i].r * w + isl[i].c] = i;
    }
    for (var i = 0; i < isl.length; i++) {
      final s = isl[i];
      for (var c = s.c + 1; c < w; c++) {
        final j = at[s.r * w + c];
        if (j >= 0) {
          edges.add(Edge(i, j, true));
          break;
        }
      }
      for (var r = s.r + 1; r < h; r++) {
        final j = at[r * w + s.c];
        if (j >= 0) {
          edges.add(Edge(i, j, false));
          break;
        }
      }
    }
    inc = List.generate(isl.length, (_) => <int>[]);
    cross = List.generate(edges.length, (_) => <int>[]);
    for (var e = 0; e < edges.length; e++) {
      final x = edges[e];
      inc[x.a].add(e);
      inc[x.b].add(e);
      _pair[x.a * 4096 + x.b] = e;
      _pair[x.b * 4096 + x.a] = e;
      if (!x.horiz) continue;
      final r = isl[x.a].r, c0 = isl[x.a].c, c1 = isl[x.b].c;
      for (var f = 0; f < edges.length; f++) {
        final y = edges[f];
        if (y.horiz) continue;
        final c = isl[y.a].c, r0 = isl[y.a].r, r1 = isl[y.b].r;
        if (r0 < r && r < r1 && c0 < c && c < c1) {
          cross[e].add(f);
          cross[f].add(e);
        }
      }
    }
  }

  int? edgeBetween(int a, int b) => _pair[a * 4096 + b];

  /// The other island of edge [e].
  int other(int e, int i) => edges[e].a == i ? edges[e].b : edges[e].a;

  List<int> flat() => [
    for (final s in isl) ...[s.r, s.c, s.need],
  ];
  static Board fromFlat(int w, int h, List<int> f) =>
      Board(w, h, [for (var k = 0; k + 2 < f.length; k += 3) Island(f[k], f[k + 1], f[k + 2])]);
}

/// Something the solver worked out: [edge] gets at least [count] bridges.
class Step {
  final String why; // full, min, cut, trial
  final int edge, count;
  final int island; // the burrow the reasoning is about (-1 if none)
  const Step(this.why, this.edge, this.count, this.island);
}

/// Bounds on the number of bridges on each edge, narrowed by reasoning.
class Solver {
  final Board b;
  final Int8List lo, hi;
  Step? first;
  bool _watch = false;

  Solver(this.b) : lo = Int8List(b.edges.length), hi = Int8List(b.edges.length) {
    for (var e = 0; e < b.edges.length; e++) {
      hi[e] = math.min(2, math.min(b.isl[b.edges[e].a].need, b.isl[b.edges[e].b].need));
    }
  }

  Solver._copy(Solver s) : b = s.b, lo = Int8List.fromList(s.lo), hi = Int8List.fromList(s.hi);

  bool get done {
    for (var e = 0; e < lo.length; e++) {
      if (lo[e] != hi[e]) return false;
    }
    return true;
  }

  void _raise(int e, int v, String why, int island) {
    if (_watch && first == null && v > lo[e]) first = Step(why, e, v, island);
    lo[e] = v;
  }

  /// Counting and crossing rules. -1 contradiction, 0 nothing new, 1 progress.
  int _basic() {
    var changed = 0;
    for (var e = 0; e < lo.length; e++) {
      if (lo[e] < 1) continue;
      for (final f in b.cross[e]) {
        if (lo[f] >= 1) return -1;
        if (hi[f] > 0) {
          hi[f] = 0;
          changed = 1;
        }
      }
    }
    for (var i = 0; i < b.isl.length; i++) {
      final need = b.isl[i].need, es = b.inc[i];
      var sLo = 0, sHi = 0;
      for (final e in es) {
        sLo += lo[e];
        sHi += hi[e];
      }
      if (sLo > need || sHi < need) return -1;
      if (sLo == sHi) continue;
      for (final e in es) {
        final nl = math.max(lo[e], need - (sHi - hi[e]));
        final nh = math.min(hi[e], need - (sLo - lo[e]));
        if (nl > nh) return -1;
        if (nl > lo[e]) {
          _raise(e, nl, sHi == need ? 'full' : 'min', i);
          changed = 1;
        }
        if (nh < hi[e]) {
          hi[e] = nh;
          changed = 1;
        }
      }
    }
    return changed;
  }

  /// Network rules: no group of burrows may close itself off, and an edge that
  /// is the only way left to reach part of the network must be used.
  int _links() {
    final n = b.isl.length;
    // groups joined by bridges that are certain
    final comp = Int32List(n)..fillRange(0, n, -1);
    final sizes = <int>[], open = <bool>[];
    final sumLo = Int32List(n);
    for (var e = 0; e < lo.length; e++) {
      sumLo[b.edges[e].a] += lo[e];
      sumLo[b.edges[e].b] += lo[e];
    }
    final stack = <int>[];
    for (var s = 0; s < n; s++) {
      if (comp[s] >= 0) continue;
      final id = sizes.length;
      var size = 0, opn = false;
      comp[s] = id;
      stack.add(s);
      while (stack.isNotEmpty) {
        final i = stack.removeLast();
        size++;
        if (sumLo[i] < b.isl[i].need) opn = true;
        for (final e in b.inc[i]) {
          if (lo[e] < 1) continue;
          final j = b.other(e, i);
          if (comp[j] < 0) {
            comp[j] = id;
            stack.add(j);
          }
        }
      }
      sizes.add(size);
      open.add(opn);
    }
    if (sizes.length > 1) {
      for (var k = 0; k < sizes.length; k++) {
        if (!open[k]) return -1;
      }
    }
    var changed = 0;
    // would one more bridge seal a group off from the rest?
    for (var e = 0; e < lo.length; e++) {
      if (lo[e] >= hi[e]) continue;
      final a = b.edges[e].a, c = b.edges[e].b;
      for (final add in [1, 2]) {
        if (lo[e] + add > hi[e]) break;
        final ca = comp[a], cb = comp[c];
        final size = sizes[ca] + (ca == cb ? 0 : sizes[cb]);
        if (size >= n) break;
        if (sumLo[a] + add != b.isl[a].need || sumLo[c] + add != b.isl[c].need) continue;
        var sealed = true;
        for (var i = 0; i < n && sealed; i++) {
          if ((comp[i] == ca || comp[i] == cb) && i != a && i != c && sumLo[i] < b.isl[i].need) sealed = false;
        }
        if (sealed) {
          hi[e] = lo[e] + add - 1;
          changed = 1;
          break;
        }
      }
    }
    if (changed == 1) return 1;
    // the network of possible bridges must hold together; find its cut edges
    final disc = Int32List(n)..fillRange(0, n, -1);
    final low = Int32List(n);
    var t = 0, seen = 0;
    final cuts = <int>[];
    void dfs(int u, int pe) {
      disc[u] = low[u] = t++;
      seen++;
      for (final e in b.inc[u]) {
        if (hi[e] == 0 || e == pe) continue;
        final v = b.other(e, u);
        if (disc[v] < 0) {
          dfs(v, e);
          low[u] = math.min(low[u], low[v]);
          if (low[v] > disc[u]) cuts.add(e);
        } else {
          low[u] = math.min(low[u], disc[v]);
        }
      }
    }

    dfs(0, -1);
    if (seen < n) return -1;
    for (final e in cuts) {
      if (lo[e] == 0) {
        _raise(e, 1, 'cut', -1);
        changed = 1;
      }
    }
    return changed;
  }

  /// Try each choice on one edge; any that leads to a dead end is ruled out.
  int _trial() {
    for (var e = 0; e < lo.length; e++) {
      if (lo[e] == hi[e]) continue;
      final okLo =
          (Solver._copy(this)
                ..lo[e] = lo[e]
                ..hi[e] = lo[e])
              .settle(2);
      final okHi =
          (Solver._copy(this)
                ..lo[e] = hi[e]
                ..hi[e] = hi[e])
              .settle(2);
      if (!okLo && !okHi) return -1;
      if (!okLo) {
        _raise(e, lo[e] + 1, 'trial', -1);
        return 1;
      }
      if (!okHi) {
        hi[e] = hi[e] - 1;
        return 1;
      }
    }
    return 0;
  }

  /// Reason with every rule up to [tier] until stuck. False on a contradiction.
  bool settle(int tier) {
    while (true) {
      if (_watch && first != null) return true;
      var r = _basic();
      if (r < 0) return false;
      if (r > 0) continue;
      if (tier >= 2) {
        r = _links();
        if (r < 0) return false;
        if (r > 0) continue;
      }
      if (tier >= 3) {
        r = _trial();
        if (r < 0) return false;
        if (r > 0) continue;
      }
      return true;
    }
  }
}

/// True when [v] (bridges per edge) is a full, correct answer.
bool isSolved(Board b, List<int> v) {
  for (var e = 0; e < v.length; e++) {
    if (v[e] > 0) {
      for (final f in b.cross[e]) {
        if (v[f] > 0) return false;
      }
    }
  }
  for (var i = 0; i < b.isl.length; i++) {
    var s = 0;
    for (final e in b.inc[i]) {
      s += v[e];
    }
    if (s != b.isl[i].need) return false;
  }
  return connectedGroups(b, v).length == 1;
}

/// Groups of islands joined by the bridges in [v].
List<List<int>> connectedGroups(Board b, List<int> v) {
  final n = b.isl.length, seen = List.filled(n, false), out = <List<int>>[];
  for (var s = 0; s < n; s++) {
    if (seen[s]) continue;
    final g = <int>[s];
    seen[s] = true;
    for (var k = 0; k < g.length; k++) {
      for (final e in b.inc[g[k]]) {
        if (v[e] == 0) continue;
        final j = b.other(e, g[k]);
        if (!seen[j]) {
          seen[j] = true;
          g.add(j);
        }
      }
    }
    out.add(g);
  }
  return out;
}

/// The next thing a person could work out, given the bridges they already
/// have (all of which must be correct). Null if nothing can be found.
Step? nextStep(Board b, List<int> have) {
  final s = Solver(b);
  for (var e = 0; e < have.length; e++) {
    s.lo[e] = have[e];
    if (s.hi[e] < have[e]) s.hi[e] = have[e];
  }
  s._watch = true;
  for (final tier in [1, 2, 3]) {
    if (!s.settle(tier)) return null;
    if (s.first != null) return s.first;
  }
  return null;
}

/// Grade: 0 easy (counting), 1 medium (network rules), 2 hard (trying a
/// choice and following it through). Null if the solver can't finish it.
({int grade, List<int> sol})? grade(Board b) {
  final s = Solver(b);
  for (var t = 1; t <= 3; t++) {
    if (!s.settle(t)) return null;
    if (s.done) {
      final sol = [for (final v in s.lo) v];
      return isSolved(b, sol) ? (grade: t - 1, sol: sol) : null;
    }
  }
  return null;
}

class Puzzle {
  final Board board;
  final List<int> sol;
  final int grade;
  Puzzle(this.board, this.sol, this.grade);
}

/// Grows a random network of burrows and bridges on a w×h grid.
Board? _grow(int w, int h, int target, double dbl, double loops, double Function() rnd) {
  final at = Int32List(w * h)..fillRange(0, w * h, -1);
  final used = Uint8List(w * h); // a bridge passes through
  final pos = <int>[];
  final links = <(int, int, int)>[];
  int ri(int n) => (rnd() * n).floor();

  bool nearIsland(int r, int c) {
    for (final (dr, dc) in const [(0, 1), (0, -1), (1, 0), (-1, 0)]) {
      final rr = r + dr, cc = c + dc;
      if (rr >= 0 && rr < h && cc >= 0 && cc < w && at[rr * w + cc] >= 0) return true;
    }
    return false;
  }

  final r0 = ri(h), c0 = ri(w);
  at[r0 * w + c0] = 0;
  pos.add(r0 * w + c0);
  final maxLen = math.max(3, (math.max(w, h) * .6).round());
  var tries = 0;
  while (pos.length < target && tries++ < target * 60) {
    final i = ri(pos.length);
    final (dr, dc) = const [(0, 1), (0, -1), (1, 0), (-1, 0)][ri(4)];
    final len = 2 + (rnd() * rnd() * (maxLen - 1)).floor();
    final r = pos[i] ~/ w, c = pos[i] % w;
    final r2 = r + dr * len, c2 = c + dc * len;
    if (r2 < 0 || r2 >= h || c2 < 0 || c2 >= w) continue;
    final t = r2 * w + c2;
    if (at[t] >= 0 || used[t] > 0 || nearIsland(r2, c2)) continue;
    var clear = true;
    for (var k = 1; k < len && clear; k++) {
      final x = (r + dr * k) * w + c + dc * k;
      if (at[x] >= 0 || used[x] > 0) clear = false;
    }
    if (!clear) continue;
    for (var k = 1; k < len; k++) {
      used[(r + dr * k) * w + c + dc * k] = 1;
    }
    at[t] = pos.length;
    pos.add(t);
    links.add((i, pos.length - 1, rnd() < dbl ? 2 : 1));
  }
  if (pos.length < target * .8) return null;
  // provisional board to know which burrows see each other
  final shape = Board(w, h, [for (final p in pos) Island(p ~/ w, p % w, 0)]);
  final count = List<int>.filled(shape.edges.length, 0);
  for (final (a, b2, k) in links) {
    count[shape.edgeBetween(a, b2)!] = k;
  }
  // a few extra bridges make loops, which make for more interesting puzzles
  final order = [for (var e = 0; e < count.length; e++) e];
  for (var k = order.length - 1; k > 0; k--) {
    final j = ri(k + 1);
    final x = order[k];
    order[k] = order[j];
    order[j] = x;
  }
  for (final e in order) {
    if (count[e] > 0 || rnd() >= loops) continue;
    if (shape.cross[e].any((f) => count[f] > 0)) continue;
    count[e] = rnd() < dbl ? 2 : 1;
  }
  final need = List<int>.filled(pos.length, 0);
  for (var e = 0; e < count.length; e++) {
    need[shape.edges[e].a] += count[e];
    need[shape.edges[e].b] += count[e];
  }
  return Board(w, h, [for (var i = 0; i < pos.length; i++) Island(pos[i] ~/ w, pos[i] % w, need[i])]);
}

/// Puzzle sizes, smallest to largest: columns × rows (boards are taller than
/// wide, and turn sideways on wide screens).
const sizes = <(int, int)>[(6, 8), (7, 9), (8, 11), (9, 12), (10, 13)];
String sizeName(int s) => '${sizes[s].$1}×${sizes[s].$2}';

/// A puzzle of size index [size] and difficulty [d] (0 easy, 1 medium, 2 hard).
/// The same seed always gives the same puzzle.
Puzzle generate(int size, int d, [int? seed]) {
  final rnd = seed == null ? _sys : mulberry(seed);
  final (w, h) = sizes[size];
  final target = (w * h * .23).round();
  final dbl = const [.45, .32, .25][d], loops = const [.18, .3, .4][d];
  Puzzle? best;
  for (var a = 0; a < 400; a++) {
    final b = _grow(w, h, target, dbl, loops, rnd);
    if (b == null) continue;
    final g = grade(b);
    if (g == null) continue;
    final p = Puzzle(b, g.sol, g.grade);
    if (g.grade == d) return p;
    if (best == null || (g.grade - d).abs() < (best.grade - d).abs()) best = p;
  }
  return best!;
}

({int size, int d}) levelCfg(int l) => (
  size: l <= 4
      ? 0
      : l <= 12
      ? 1
      : l <= 26
      ? 2
      : l <= 45
      ? 3
      : 4,
  d: l <= 2 ? 0 : (l - 1) % 3,
);

int levelSeed(int l) => 2000 + l * 7919;
int dailySeed(DateTime d) => d.year * 10000 + d.month * 100 + d.day;
