import 'package:bunny_bridges/engine.dart';
import 'package:flutter_test/flutter_test.dart';

// Independent brute-force count of answers, to check the grader's uniqueness claim.
int count(Board b) {
  final ne = b.edges.length, v = List.filled(ne, 0);
  final lastEdge = List.filled(b.isl.length, -1);
  for (var e = 0; e < ne; e++) {
    lastEdge[b.edges[e].a] = e;
    lastEdge[b.edges[e].b] = e;
  }
  var found = 0;
  int sum(int i) {
    var s = 0;
    for (final e in b.inc[i]) {
      s += v[e];
    }
    return s;
  }

  void go(int e) {
    if (found > 1) return;
    if (e == ne) {
      if (isSolved(b, v)) found++;
      return;
    }
    for (var k = 0; k <= 2; k++) {
      v[e] = k;
      if (k > 0 && b.cross[e].any((f) => f < e && v[f] > 0)) continue;
      final a = b.edges[e].a, c = b.edges[e].b;
      final sa = sum(a), sc = sum(c);
      if (sa > b.isl[a].need || sc > b.isl[c].need) continue;
      if (lastEdge[a] == e && sa != b.isl[a].need) continue;
      if (lastEdge[c] == e && sc != b.isl[c].need) continue;
      go(e + 1);
    }
    v[e] = 0;
  }

  go(0);
  return found;
}

void main() {
  test('every graded puzzle has exactly one answer (brute force check)', () {
    for (var size = 0; size < 3; size++) {
      for (var d = 0; d < 3; d++) {
        for (var k = 0; k < 6; k++) {
          final p = generate(size, d, 5 + k * 101 + size * 13 + d);
          expect(isSolved(p.board, p.sol), isTrue);
          expect(count(p.board), 1, reason: 'size $size difficulty $d seed $k');
        }
      }
    }
  });

  test('levels and dailies are the same every time', () {
    for (final l in [1, 5, 17, 40, 60]) {
      final c = levelCfg(l);
      final a = generate(c.size, c.d, levelSeed(l)), b = generate(c.size, c.d, levelSeed(l));
      expect(a.board.flat(), b.board.flat());
      expect(a.grade, c.d, reason: 'level $l grade');
    }
  });

  test('hints walk all the way to the answer', () {
    for (var d = 0; d < 3; d++) {
      final p = generate(2, d, 77 + d);
      final v = List.filled(p.sol.length, 0);
      for (var k = 0; k < 200 && !isSolved(p.board, v); k++) {
        final s = nextStep(p.board, v);
        expect(s, isNotNull);
        expect(s!.count, lessThanOrEqualTo(p.sol[s.edge]));
        v[s.edge] = s.count;
      }
      expect(v, p.sol);
    }
  });
}
