// Game rules and saved state. Saved under "bunnybridges.v1":
// {S: current puzzle, O: options, P: progress}.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'audio/sound.dart';
import 'engine.dart';
import 'platform/platform.dart';

const diffNames = ['Easy', 'Medium', 'Hard'];

String fmt(num secs) {
  final t = secs.floor();
  final h = t ~/ 3600, m = (t ~/ 60) % 60, s = (t % 60).toString().padLeft(2, '0');
  return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
}

String dayKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
String dayLabel(DateTime d) => '${_days[d.weekday - 1]}, ${_months[d.month - 1]} ${d.day}';

const dailySize = 2, dailyDiff = 1;

class PuzzleState {
  String kind; // level, daily, free
  int size, d, w, h;
  List<int> isl, sol, v; // islands (r, c, need)…, answer and current bridges per edge
  int time;
  bool done;
  List<List<int>> undo;
  int? level;
  String? day;
  late final Board board = Board.fromFlat(w, h, isl);

  PuzzleState({
    required this.kind,
    required this.size,
    required this.d,
    required this.w,
    required this.h,
    required this.isl,
    required this.sol,
    required this.v,
    this.time = 0,
    this.done = false,
    List<List<int>>? undo,
    this.level,
    this.day,
  }) : undo = undo ?? [];

  /// Bridges at island [i] right now.
  int count(int i) {
    var s = 0;
    for (final e in board.inc[i]) {
      s += v[e];
    }
    return s;
  }

  int get happy {
    var k = 0;
    for (var i = 0; i < board.isl.length; i++) {
      if (count(i) == board.isl[i].need) k++;
    }
    return k;
  }

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'size': size,
    'd': d,
    'w': w,
    'h': h,
    'isl': isl,
    'sol': sol,
    'v': v,
    'time': time,
    'done': done,
    'undo': undo,
    if (level != null) 'L': level,
    if (day != null) 'day': day,
  };

  static List<int> _ints(dynamic x) => (x as List).map((e) => (e as num).toInt()).toList();

  static PuzzleState? fromJson(dynamic j) {
    try {
      if (j is! Map || j['isl'] == null) return null;
      final st = PuzzleState(
        kind: j['kind'] as String? ?? 'free',
        size: (j['size'] as num).toInt(),
        d: (j['d'] as num? ?? 0).toInt(),
        w: (j['w'] as num).toInt(),
        h: (j['h'] as num).toInt(),
        isl: _ints(j['isl']),
        sol: _ints(j['sol']),
        v: _ints(j['v']),
        time: (j['time'] as num? ?? 0).floor(),
        done: j['done'] == true,
        undo: ((j['undo'] as List?) ?? []).map(_ints).toList(),
        level: (j['L'] as num?)?.toInt(),
        day: j['day'] as String?,
      );
      if (st.board.edges.length != st.v.length || st.sol.length != st.v.length) return null;
      return st;
    } catch (_) {
      return null;
    }
  }
}

class Options {
  bool countdown = false, music = true, sfx = true;
  Map<String, dynamic> toJson() => {'countdown': countdown, 'music': music, 'sfx': sfx};
  void read(dynamic j) {
    if (j is! Map) return;
    countdown = j['countdown'] as bool? ?? countdown;
    music = j['music'] as bool? ?? music;
    sfx = j['sfx'] as bool? ?? sfx;
  }
}

class Progress {
  int level = 1, wins = 0, streak = 0, bridges = 0;
  bool seenHow = false;
  Map<String, int> daily = {}, best = {};
  List<int> friends = List.filled(8, 0);
  Map<String, dynamic> toJson() => {
    'level': level,
    'daily': daily,
    'best': best,
    'wins': wins,
    'seenHow': seenHow,
    'friends': friends,
    'streak': streak,
    'bridges': bridges,
  };
  void read(dynamic j) {
    if (j is! Map) return;
    Map<String, int> m(dynamic v) =>
        v is Map ? v.map((k, x) => MapEntry(k.toString(), (x as num).floor())) : <String, int>{};
    level = (j['level'] as num? ?? 1).toInt();
    wins = (j['wins'] as num? ?? 0).toInt();
    streak = (j['streak'] as num? ?? 0).toInt();
    bridges = (j['bridges'] as num? ?? 0).toInt();
    seenHow = j['seenHow'] as bool? ?? false;
    daily = m(j['daily']);
    best = m(j['best']);
    final f = j['friends'];
    if (f is List) friends = [for (var k = 0; k < 8; k++) k < f.length ? (f[k] as num).toInt() : 0];
  }
}

enum Sheet { none, start, drawer, menu, how, win, stats }

/// Something the board should animate once.
class BoardFx {
  final String kind; // pop (burrow full), block (bridges would cross)
  final int target; // island for pop, edge for block
  final int id;
  BoardFx(this.kind, this.target, this.id);
}

/// Mascot moods, as bunny numbers.
const _moods = {'idle': 0, 'good': 3, 'bad': 5, 'hint': 2, 'win': 6, 'think': 1};
const _cheer = [
  'Hop hop!',
  'That burrow is all set.',
  'Nice bridge work.',
  'Cozy!',
  'Another bunny says hi.',
  'Perfect.',
];

String whyText(Step s, Board b) {
  final need = s.island >= 0 ? b.isl[s.island].need : 0;
  switch (s.why) {
    case 'full':
      return 'This burrow needs $need, and that is every bridge it has room for, so they all go in.';
    case 'min':
      return 'This burrow needs $need. Even if every other way gets all the bridges it can, '
          'this way still needs ${s.count == 1 ? 'one' : 'two'}.';
    case 'cut':
      return 'This is the only way left to link these burrows to the rest, so a bridge goes here.';
    default:
      return 'Leaving this one empty runs into a dead end a few moves later, so a bridge goes here.';
  }
}

class Game extends ChangeNotifier {
  PuzzleState? s;
  final o = Options();
  var p = Progress();
  final sound = Sound();
  Sheet sheet = Sheet.start;
  String msg = 'Drag from a burrow to build a bridge.';
  List<int> hlEdges = [];
  List<int> hlIslands = [];
  int sel = -1; // selected island
  int mascot = 0;
  int mascotPulse = 0;
  bool mascotBad = false;
  int winPulse = 0, confettiPulse = 0;
  final fx = <BoardFx>[];
  int _fxId = 0;
  String unlock = '', winBest = '', nextLabel = '';
  bool winRecord = false;
  ({int size, int d}) pick = (size: 1, d: 0);
  bool busy = false;
  bool appActive = true;
  Timer? _clock;
  final _rnd = math.Random();

  Future<void> load() async {
    dynamic d;
    try {
      final raw = await loadSave();
      if (raw != null) d = jsonDecode(raw);
    } catch (_) {}
    if (d is Map) {
      o.read(d['O']);
      p.read(d['P']);
    }
    sound.music = o.music;
    sound.sfx = o.sfx;
    final st = d is Map ? PuzzleState.fromJson(d['S']) : null;
    if (st != null) {
      s = st;
      msg = st.done ? 'Solved! Tap Puzzles for another.' : 'Welcome back. Your bridges are right where you left them.';
    } else {
      _newPuzzle('level', level: p.level);
    }
    sheet = Sheet.start;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _tickClock());
    notifyListeners();
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  void save() {
    try {
      writeSave(jsonEncode({'S': s?.toJson(), 'O': o.toJson(), 'P': p.toJson()}));
    } catch (_) {}
  }

  void _tickClock() {
    final st = s;
    if (st == null || st.done || !appActive || sheet != Sheet.none) return;
    st.time++;
    if (st.time % 5 == 0) save();
    notifyListeners();
  }

  void say(String t) {
    msg = t;
    notifyListeners();
  }

  void react(String k) {
    mascot = _moods[k]!;
    mascotBad = k == 'bad';
    mascotPulse++;
  }

  void play(String name, [int arg = 0]) => sound.play(name, arg);

  void click() {
    play('click');
    buzz('tap');
  }

  // ---------- puzzles

  void _newPuzzle(String kind, {int? level, int? size, int? d}) {
    int sz, dd;
    int? seed;
    String? day;
    if (kind == 'level') {
      final c = levelCfg(level!);
      sz = c.size;
      dd = c.d;
      seed = levelSeed(level);
    } else if (kind == 'daily') {
      final t = DateTime.now();
      sz = dailySize;
      dd = dailyDiff;
      seed = dailySeed(t);
      day = dayKey(t);
    } else {
      sz = size!;
      dd = d!;
    }
    final pz = generate(sz, dd, seed);
    s = PuzzleState(
      kind: kind,
      size: sz,
      d: dd,
      w: pz.board.w,
      h: pz.board.h,
      isl: pz.board.flat(),
      sol: pz.sol,
      v: List.filled(pz.sol.length, 0),
      level: level,
      day: day,
    );
    sel = -1;
    hlEdges = [];
    hlIslands = [];
    msg = 'Drag from a burrow to build a bridge.';
  }

  Future<void> startPuzzle(String kind, {int? level, int? size, int? d}) async {
    sheet = Sheet.none;
    busy = true;
    msg = 'Digging new burrows…';
    notifyListeners();
    await Future<void>.delayed(const Duration(milliseconds: 30));
    _newPuzzle(kind, level: level, size: size, d: d);
    busy = false;
    save();
    notifyListeners();
  }

  void startLevel() => startPuzzle('level', level: p.level);
  void startDaily() => startPuzzle('daily');
  void startFree() => startPuzzle('free', size: pick.size, d: pick.d);
  void next() {
    final st = s!;
    st.kind == 'free' ? startPuzzle('free', size: st.size, d: st.d) : startLevel();
  }

  bool get playable => s != null && !s!.done && !busy;

  void _push() {
    final st = s!;
    st.undo.add(List.of(st.v));
    if (st.undo.length > 400) st.undo.removeAt(0);
  }

  void _fx(String kind, int target) {
    fx.add(BoardFx(kind, target, ++_fxId));
    final id = _fxId;
    Future.delayed(const Duration(milliseconds: 900), () {
      fx.removeWhere((f) => f.id == id);
      notifyListeners();
    });
  }

  /// Tap on a burrow: select it, or build toward it from the selected one.
  void tapIsland(int i) {
    if (!playable) return;
    final st = s!;
    if (sel == i) {
      sel = -1;
      click();
    } else if (sel >= 0 && st.board.edgeBetween(sel, i) != null) {
      final e = st.board.edgeBetween(sel, i)!;
      sel = -1;
      cycle(e);
      return;
    } else {
      sel = i;
      click();
      if (st.board.inc[i].isEmpty) say('This burrow has no neighbors in a straight line.');
    }
    notifyListeners();
  }

  void clearSelection() {
    if (sel < 0) return;
    sel = -1;
    notifyListeners();
  }

  /// Add a bridge on edge [e] (0, 1, 2, then back to 0).
  void cycle(int e) {
    if (!playable) return;
    final st = s!, b = st.board;
    sel = -1;
    final nv = st.v[e] == 2 ? 0 : st.v[e] + 1;
    if (nv > 0) {
      final blocker = b.cross[e].where((f) => st.v[f] > 0).toList();
      if (blocker.isNotEmpty) {
        for (final f in blocker) {
          _fx('block', f);
        }
        play('wrong');
        buzz('wrong');
        react('bad');
        msg = "Bridges can't cross. Take that one down first.";
        notifyListeners();
        return;
      }
    }
    _push();
    hlEdges = [];
    hlIslands = [];
    st.v[e] = nv;
    final ends = [b.edges[e].a, b.edges[e].b];
    if (nv == 0) {
      play('clear');
      buzz('tap');
      msg = '';
    } else {
      play('place', nv * 3 + ends.fold<int>(0, (a, i) => a + b.isl[i].need) % 3);
      buzz('place');
      final full = ends.where((i) => st.count(i) == b.isl[i].need).toList();
      final over = ends.where((i) => st.count(i) > b.isl[i].need).toList();
      if (over.isNotEmpty) {
        msg = 'That burrow has more bridges than its number now.';
        react('think');
      } else if (full.isNotEmpty) {
        for (final i in full) {
          _fx('pop', i);
        }
        Future.delayed(const Duration(milliseconds: 90), () => play('pop'));
        react('good');
        msg = _rnd.nextInt(3) == 0 ? _cheer[_rnd.nextInt(_cheer.length)] : msg;
      }
    }
    _check();
  }

  /// Drag from burrow [i] in display direction ([dx], [dy]); [toDisplay] maps
  /// grid (row, col) to the direction it appears on screen.
  void dragFrom(int i, double dx, double dy, (double, double) Function(int dr, int dc) toDisplay) {
    if (!playable) return;
    final st = s!, b = st.board;
    int? best;
    var bestDot = .7;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len == 0) return;
    for (final e in b.inc[i]) {
      final j = b.other(e, i);
      final dr = (b.isl[j].r - b.isl[i].r).sign, dc = (b.isl[j].c - b.isl[i].c).sign;
      final (x, y) = toDisplay(dr, dc);
      final dot = (x * dx + y * dy) / len;
      if (dot > bestDot) {
        bestDot = dot;
        best = e;
      }
    }
    if (best == null) {
      play('clear');
      say('No burrow that way.');
      return;
    }
    cycle(best);
  }

  void _check() {
    final st = s!, b = st.board;
    if (st.happy == b.isl.length) {
      if (isSolved(b, st.v)) {
        _win();
      } else {
        final g = connectedGroups(b, st.v);
        msg =
            'Every burrow has its number, but the bridges make ${g.length} separate groups. '
            'They all need to link up into one.';
        react('think');
      }
    }
    save();
    notifyListeners();
  }

  void _win() {
    final st = s!, b = st.board;
    st.done = true;
    sel = -1;
    hlEdges = [];
    hlIslands = [];
    final k = '${st.size}-${st.d}', t = st.time;
    p.wins++;
    winRecord = p.best[k] == null || t < p.best[k]!;
    if (winRecord) p.best[k] = t;
    for (final x in b.isl) {
      p.friends[x.need - 1]++;
    }
    p.bridges += st.v.fold<int>(0, (a, x) => a + x);
    unlock = '';
    if (st.kind == 'level' && st.level! >= p.level) {
      p.level = st.level! + 1;
      final nx = levelCfg(p.level).size;
      if (nx > st.size) unlock = 'New: ${sizeName(nx)} boards unlocked!';
    }
    if (st.kind == 'daily' && p.daily[st.day] == null) {
      final y = DateTime.now().subtract(const Duration(days: 1));
      p.streak = p.daily[dayKey(y)] != null ? p.streak + 1 : 1;
      unlock = p.streak > 1 ? '${p.streak}-day streak!' : '';
    }
    if (st.kind == 'daily') p.daily[st.day!] = math.min(t, p.daily[st.day] ?? t);
    final nm = '${sizeName(st.size)} ${diffNames[st.d]}';
    winBest = winRecord ? 'Best $nm time so far!' : 'Best $nm time is ${fmt(p.best[k]!)}.';
    nextLabel = st.kind == 'level'
        ? 'Level ${p.level}'
        : st.kind == 'daily'
        ? 'Back to Level ${p.level}'
        : 'Another one';
    msg = 'Solved! Every bunny can visit every other bunny.';
    react('win');
    play('win');
    buzz('win');
    winPulse++;
    Future.delayed(const Duration(milliseconds: 1500), () {
      if (s == st && st.done) {
        sheet = Sheet.win;
        confettiPulse++;
        if (unlock.isNotEmpty) play('level');
        notifyListeners();
      }
    });
  }

  String get modeLabel {
    final st = s;
    if (st == null) return '';
    return st.kind == 'level'
        ? 'Level ${st.level}'
        : st.kind == 'daily'
        ? 'Daily'
        : '${sizeName(st.size)} ${diffNames[st.d]}';
  }

  String get shareText {
    final st = s!;
    return 'I solved Bunny Bridges $modeLabel (${sizeName(st.size)} ${diffNames[st.d]}) in ${fmt(st.time)}! 🐰';
  }

  void hint() {
    final st = s;
    if (st == null || st.done || busy) return;
    final before = st.v.join();
    _hint();
    if (st.v.join() != before) {
      play('hint');
      buzz('place');
      react('hint');
    }
    notifyListeners();
  }

  void _hint() {
    final st = s!, b = st.board;
    sel = -1;
    final wrong = [
      for (var e = 0; e < st.v.length; e++)
        if (st.v[e] > st.sol[e]) e,
    ];
    if (wrong.isNotEmpty) {
      _push();
      final e = wrong.first;
      st.v[e] = st.sol[e];
      hlEdges = [e];
      hlIslands = [b.edges[e].a, b.edges[e].b];
      msg = st.sol[e] == 0
          ? "This bridge didn't belong, so it came down."
          : 'This spot had one bridge too many, so one came down.';
      save();
      return;
    }
    final x = nextStep(b, st.v);
    _push();
    if (x == null || x.count <= st.v[x.edge]) {
      final e = [
        for (var e = 0; e < st.v.length; e++)
          if (st.v[e] < st.sol[e]) e,
      ].firstOrNull;
      if (e == null) return;
      st.v[e] = st.sol[e];
      hlEdges = [e];
      hlIslands = [b.edges[e].a, b.edges[e].b];
      msg = 'Here is a bridge to get you going.';
      _check();
      return;
    }
    st.v[x.edge] = x.count;
    hlEdges = [x.edge];
    hlIslands = x.island >= 0 ? [x.island] : [b.edges[x.edge].a, b.edges[x.edge].b];
    msg = whyText(x, b);
    _check();
  }

  void undo() {
    final st = s;
    if (st == null || st.done) return;
    if (st.undo.isEmpty) {
      say('Nothing to undo.');
      return;
    }
    st.v = st.undo.removeLast();
    sel = -1;
    hlEdges = [];
    hlIslands = [];
    msg = '';
    click();
    save();
    notifyListeners();
  }

  void restart() {
    final st = s!;
    sheet = Sheet.none;
    st.v = List.filled(st.v.length, 0);
    st.undo = [];
    st.time = 0;
    st.done = false;
    sel = -1;
    hlEdges = [];
    hlIslands = [];
    msg = 'Fresh start on the same puzzle.';
    click();
    react('idle');
    save();
    notifyListeners();
  }

  void resetProgress() {
    p = Progress()..seenHow = true;
    save();
    msg = 'Progress reset. Fresh start!';
    notifyListeners();
  }

  // ---------- sheets and options

  void open(Sheet x) {
    sheet = x;
    notifyListeners();
  }

  void close() {
    sheet = Sheet.none;
    notifyListeners();
  }

  void playPressed() {
    sound.start();
    sound.setMusic(o.music);
    play('level');
    sheet = Sheet.none;
    react('idle');
    if (!p.seenHow) {
      p.seenHow = true;
      save();
      Future.delayed(const Duration(milliseconds: 250), () => open(Sheet.how));
    }
    notifyListeners();
  }

  void setOption(String k, bool v) {
    switch (k) {
      case 'countdown':
        o.countdown = v;
        click();
      case 'music':
        o.music = v;
        sound.start();
        sound.setMusic(v);
      case 'sfx':
        o.sfx = v;
        sound.sfx = v;
        sound.start();
        if (v) play('click');
    }
    save();
    notifyListeners();
  }

  bool get soundOn => o.music || o.sfx;
  void toggleSound() {
    final on = !soundOn;
    o.music = on;
    o.sfx = on;
    sound.sfx = on;
    sound.start();
    sound.setMusic(on);
    save();
    if (on) play('click');
    notifyListeners();
  }

  void setPick({int? size, int? d}) {
    pick = (size: size ?? pick.size, d: d ?? pick.d);
    click();
    notifyListeners();
  }

  void lifecycle(bool active) {
    appActive = active;
    sound.suspend(!active);
    if (!active) save();
  }
}
