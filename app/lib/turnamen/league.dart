/// Data turnamen PCC, dibaca dari tabel Supabase `pcc_league_state` (sama dengan
/// portal pccdepok.my.id). Semua perhitungan di sini meniru portal: poin
/// liga/grup = 3 per set yang dimenangkan, babak gugur 1 set atau BO3.
library;

/// Satu skor set: [a] untuk pasangan kiri (home / A), [b] untuk kanan.
typedef SetScore = ({int a, int b});

enum TourType { liga, grup, gugur }

TourType _type(Object? v) => switch (v) {
  'GRUP' => TourType.grup,
  'GUGUR' => TourType.gugur,
  _ => TourType.liga,
};

String tourTypeLabel(TourType t) => switch (t) {
  TourType.liga => 'Liga',
  TourType.grup => 'Fase Grup + Babak Gugur',
  TourType.gugur => 'Babak Gugur',
};

/// Poin per set yang dimenangkan di liga/grup.
const pointsPerSet = 3;

List<SetScore?>? _sets(Object? raw) {
  if (raw is! List || raw.isEmpty) return null;
  final out = <SetScore?>[
    for (final x in raw.take(3))
      if (x is List && x.length >= 2) (a: _int(x[0]), b: _int(x[1])) else null,
  ];
  return out.any((e) => e != null) ? out : null;
}

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String? _str(Object? v) => v == null ? null : '$v';

class LeagueTeam {
  const LeagueTeam({required this.id, required this.name, this.withdrawn = false});
  final String id;
  final String name;
  final bool withdrawn;
}

class LeagueGroup {
  const LeagueGroup({required this.id, required this.teamIds});
  final String id;
  final List<String> teamIds;
}

/// Partai liga / grup.
class LeagueMatch {
  const LeagueMatch({
    required this.id,
    required this.day,
    required this.group,
    required this.home,
    required this.away,
    this.sets,
    this.wo,
    this.by = '',
  });
  final String id;
  final int day;
  final String group;
  final String home;
  final String away;
  final List<SetScore?>? sets;

  /// 'A' (home menang WO) / 'B' / null.
  final String? wo;
  final String by;

  int get filledSets => sets?.where((s) => s != null).length ?? 0;
}

/// Partai babak gugur.
class KoMatch {
  const KoMatch({required this.id, this.a, this.b, this.bye = false, this.sets, this.wo, this.tb, this.by = ''});
  final String id;
  final String? a;
  final String? b;
  final bool bye;
  final List<SetScore?>? sets;
  final String? wo;
  final String? tb;
  final String by;

  bool get started => !bye && (wo != null || (sets?.any((s) => s != null) ?? false));
}

class KoRound {
  const KoRound(this.name, this.matches);
  final String name;
  final List<KoMatch> matches;
}

/// Hasil satu partai dari sudut pasangan A (home / kiri).
class Outcome {
  const Outcome({
    required this.winner,
    this.setsA = 0,
    this.setsB = 0,
    this.ptsA = 0,
    this.ptsB = 0,
    this.wo = false,
    this.bye = false,
  });

  /// 'A', 'B', atau 'D' (1–1 di 2 set).
  final String winner;
  final int setsA, setsB, ptsA, ptsB;
  final bool wo, bye;
}

class StandingRow {
  StandingRow(this.id, this.name);
  final String id;
  final String name;
  int played = 0;

  /// Set menang / kalah.
  int won = 0, lost = 0;
  int pf = 0, pa = 0;
  int pts = 0;
  final List<String> form = [];
  int get setDiff => won - lost;
  int get pointDiff => pf - pa;
}

class StandingSection {
  const StandingSection(this.title, this.rows, this.advance);
  final String title;
  final List<StandingRow> rows;

  /// Jumlah teratas yang lolos (0 = liga).
  final int advance;
}

class League {
  League({
    required this.id,
    required this.name,
    required this.type,
    required this.format,
    required this.legs,
    required this.advance,
    required this.koBestOf,
    required this.teams,
    required this.groups,
    required this.matches,
    required this.koRounds,
    required this.koThird,
    required this.dayDates,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final TourType type;

  /// Set per partai liga/grup: 1 atau 2.
  final int format;
  final int legs;
  final int advance;

  /// Babak gugur: 1, 3 (BO3), atau 2 (format lama, 2 set + agregat).
  final int koBestOf;
  final List<LeagueTeam> teams;
  final List<LeagueGroup> groups;
  final List<LeagueMatch> matches;
  final List<KoRound> koRounds;
  final KoMatch? koThird;
  final Map<int, DateTime> dayDates;
  final DateTime? updatedAt;

  factory League.fromRow(Map<String, Object?> row) {
    final d = ((row['data'] as Map?) ?? const {}).cast<String, Object?>();
    final teams = [
      for (final t in (d['teams'] as List?) ?? const [])
        if (t is Map && t['id'] != null && t['name'] != null)
          LeagueTeam(id: '${t['id']}', name: '${t['name']}', withdrawn: t['status'] == 'WITHDRAWN'),
    ];
    final ko = d['ko'] is Map ? (d['ko']! as Map).cast<String, Object?>() : null;
    final rawRounds = (ko?['rounds'] as List?) ?? const [];
    final total = rawRounds.length;
    KoMatch koOf(Object? m, String fallback) {
      final x = ((m as Map?) ?? const {}).cast<String, Object?>();
      return KoMatch(
        id: _str(x['id']) ?? fallback,
        a: _str(x['a']),
        b: _str(x['b']),
        bye: x['bye'] == true,
        sets: _sets(x['sets']),
        wo: x['wo'] == 'A' || x['wo'] == 'B' ? '${x['wo']}' : null,
        tb: x['tb'] == 'A' || x['tb'] == 'B' ? '${x['tb']}' : null,
        by: _str(x['by']) ?? '',
      );
    }

    final dayDates = <int, DateTime>{};
    final dd = d['dayDates'];
    if (dd is Map) {
      dd.forEach((k, v) {
        final day = int.tryParse('$k');
        final date = DateTime.tryParse('$v');
        if (day != null && date != null) dayDates[day] = date;
      });
    }
    final kb = _int(d['koBestOf']);
    return League(
      id: '${row['id'] ?? d['id']}',
      name: _str(d['name']) ?? 'Turnamen PCC',
      type: _type(d['type']),
      format: _int(d['format']) == 2 ? 2 : 1,
      legs: _int(d['legs']) == 2 ? 2 : 1,
      advance: _int(d['advance']) == 1 ? 1 : 2,
      koBestOf: kb == 3 ? 3 : (kb == 2 ? 2 : 1),
      teams: teams,
      groups: [
        for (final g in (d['groups'] as List?) ?? const [])
          if (g is Map && g['id'] != null)
            LeagueGroup(id: '${g['id']}', teamIds: [for (final t in (g['teamIds'] as List?) ?? const []) '$t']),
      ],
      matches: [
        for (final m in (d['matches'] as List?) ?? const [])
          if (m is Map && m['id'] != null && m['home'] != null && m['away'] != null)
            LeagueMatch(
              id: '${m['id']}',
              day: _int(m['day']) < 1 ? 1 : _int(m['day']),
              group: _str(m['group']) ?? 'L',
              home: '${m['home']}',
              away: '${m['away']}',
              sets: _sets(m['sets']),
              wo: m['wo'] == 'A' || m['wo'] == 'B' ? '${m['wo']}' : null,
              by: _str(m['by']) ?? '',
            ),
      ],
      koRounds: [
        for (var r = 0; r < total; r++)
          KoRound(koRoundName(r, total), [
            for (var i = 0; i < ((rawRounds[r] as List?) ?? const []).length; i++)
              koOf((rawRounds[r] as List)[i], 'K$r-$i'),
          ]),
      ],
      koThird: ko?['third'] is Map ? koOf(ko!['third'], 'KT') : null,
      dayDates: dayDates,
      updatedAt: DateTime.tryParse('${row['updated_at'] ?? ''}'),
    );
  }

  bool get isBlank => teams.isEmpty && matches.isEmpty && koRounds.isEmpty;
  bool get hasKo => koRounds.isNotEmpty;

  String teamName(String? id) {
    if (id == null) return '—';
    for (final t in teams) {
      if (t.id == id) return t.name;
    }
    return '—';
  }

  /// Grup yang berlaku: LIGA = satu grup "L".
  List<LeagueGroup> get activeGroups => switch (type) {
    TourType.liga => [
      LeagueGroup(id: 'L', teamIds: [for (final t in teams) t.id]),
    ],
    TourType.grup => groups,
    TourType.gugur => const [],
  };

  // ------------------------------------------------------------------ liga/grup

  /// Hasil partai liga/grup; null bila belum semua set terisi.
  Outcome? matchOutcome(LeagueMatch m) {
    if (m.wo == 'A') return Outcome(winner: 'A', setsA: format, wo: true);
    if (m.wo == 'B') return Outcome(winner: 'B', setsB: format, wo: true);
    final s = m.sets;
    if (s == null) return null;
    for (var i = 0; i < format; i++) {
      if (i >= s.length || s[i] == null) return null;
    }
    var sa = 0, sb = 0, pa = 0, pb = 0;
    for (final x in s.take(format)) {
      pa += x!.a;
      pb += x.b;
      if (x.a > x.b) {
        sa++;
      } else if (x.b > x.a) {
        sb++;
      }
    }
    return Outcome(winner: sa > sb ? 'A' : (sb > sa ? 'B' : 'D'), setsA: sa, setsB: sb, ptsA: pa, ptsB: pb);
  }

  List<StandingRow> groupStandings(String gid) {
    final g = activeGroups.where((x) => x.id == gid).firstOrNull;
    if (g == null) return const [];
    final rows = {for (final id in g.teamIds) id: StandingRow(id, teamName(id))};
    final ms = matches.where((m) => m.group == gid).toList()..sort((x, y) => x.day.compareTo(y.day));
    for (final m in ms) {
      final o = matchOutcome(m);
      final a = rows[m.home], b = rows[m.away];
      if (o == null || a == null || b == null) continue;
      a.form.add(o.winner == 'A' ? 'W' : (o.winner == 'B' ? 'L' : 'D'));
      b.form.add(o.winner == 'B' ? 'W' : (o.winner == 'A' ? 'L' : 'D'));
      a.played++;
      b.played++;
      a.won += o.setsA;
      a.lost += o.setsB;
      b.won += o.setsB;
      b.lost += o.setsA;
      a.pf += o.ptsA;
      a.pa += o.ptsB;
      b.pf += o.ptsB;
      b.pa += o.ptsA;
      a.pts += pointsPerSet * o.setsA;
      b.pts += pointsPerSet * o.setsB;
    }
    int h2h(StandingRow x, StandingRow y) {
      var px = 0, py = 0;
      for (final m in ms) {
        final o = matchOutcome(m);
        if (o == null) continue;
        bool xHome;
        if (m.home == x.id && m.away == y.id) {
          xHome = true;
        } else if (m.home == y.id && m.away == x.id) {
          xHome = false;
        } else {
          continue;
        }
        px += pointsPerSet * (xHome ? o.setsA : o.setsB);
        py += pointsPerSet * (xHome ? o.setsB : o.setsA);
      }
      return py - px;
    }

    final list = rows.values.toList();
    list.sort((x, y) {
      var c = y.pts - x.pts;
      if (c != 0) return c;
      c = y.setDiff - x.setDiff;
      if (c != 0) return c;
      c = y.pointDiff - x.pointDiff;
      if (c != 0) return c;
      c = h2h(x, y);
      if (c != 0) return c;
      c = y.pf - x.pf;
      if (c != 0) return c;
      return x.name.compareTo(y.name);
    });
    return list;
  }

  List<StandingSection> get standings => switch (type) {
    TourType.liga => [StandingSection('', groupStandings('L'), 0)],
    TourType.grup => [for (final g in groups) StandingSection('GRUP ${g.id}', groupStandings(g.id), advance)],
    TourType.gugur => const [],
  };

  int get totalDays => matches.fold(0, (a, m) => m.day > a ? m.day : a);

  ({int done, int total}) get progress {
    final done = matches.where((m) => matchOutcome(m) != null).length;
    return (done: done, total: matches.length);
  }

  // ------------------------------------------------------------- babak gugur

  Outcome? koOutcome(KoMatch m) {
    if (m.bye) {
      if (m.a != null && m.b == null) return const Outcome(winner: 'A', bye: true);
      if (m.b != null && m.a == null) return const Outcome(winner: 'B', bye: true);
      return null;
    }
    if (m.a == null || m.b == null) return null;
    if (m.wo != null) {
      final n = koBestOf >= 2 ? 2 : 1;
      return Outcome(winner: m.wo!, setsA: m.wo == 'A' ? n : 0, setsB: m.wo == 'B' ? n : 0, wo: true);
    }
    final s = m.sets;
    if (s == null) return null;
    var wa = 0, wb = 0, aggA = 0, aggB = 0;
    for (final x in s) {
      if (x == null) continue;
      aggA += x.a;
      aggB += x.b;
      if (x.a > x.b) {
        wa++;
      } else if (x.b > x.a) {
        wb++;
      }
    }
    if (koBestOf == 2) {
      if (s.length < 2 || s[0] == null || s[1] == null) return null;
      String? w;
      if (wa != wb) {
        w = wa > wb ? 'A' : 'B';
      } else if (aggA != aggB) {
        w = aggA > aggB ? 'A' : 'B';
      } else if (m.tb != null) {
        w = m.tb;
      }
      return w == null ? null : Outcome(winner: w, setsA: wa, setsB: wb, ptsA: aggA, ptsB: aggB);
    }
    final need = koBestOf == 3 ? 2 : 1;
    if (wa >= need) return Outcome(winner: 'A', setsA: wa, setsB: wb, ptsA: aggA, ptsB: aggB);
    if (wb >= need) return Outcome(winner: 'B', setsA: wa, setsB: wb, ptsA: aggA, ptsB: aggB);
    return null;
  }

  String? koWinnerId(KoMatch m) {
    final o = koOutcome(m);
    if (o == null) return null;
    return o.winner == 'A' ? m.a : m.b;
  }

  /// Juara: pemenang final, atau juara klasemen liga yang sudah selesai.
  String? get champion {
    if (type == TourType.liga) {
      final p = progress;
      if (p.total == 0 || p.done < p.total) return null;
      final rows = groupStandings('L');
      return rows.isEmpty ? null : rows.first.id;
    }
    if (koRounds.isEmpty || koRounds.last.matches.isEmpty) return null;
    return koWinnerId(koRounds.last.matches.first);
  }

  ({int done, int total}) get koProgress {
    var done = 0, total = 0;
    for (final m in [...koRounds.expand((r) => r.matches), ?koThird]) {
      if (m.bye) continue;
      total++;
      if (koOutcome(m) != null) done++;
    }
    return (done: done, total: total);
  }

  /// Jumlah set yang dimainkan di satu partai (untuk form input).
  int setSlotsFor(TourMatchRef ref) => ref.isKo ? (koBestOf == 3 ? 3 : (koBestOf == 2 ? 2 : 1)) : format;

  /// Semua partai yang bisa dimainkan, dalam bentuk seragam.
  List<TourMatchRef> get allMatchRefs => [
    for (final m in matches)
      TourMatchRef(
        leagueId: id,
        matchId: m.id,
        a: m.home,
        b: m.away,
        label: type == TourType.liga ? 'Liga • Pekan ${m.day}' : 'Grup ${m.group} • Pekan ${m.day}',
        day: m.day,
        sets: m.sets,
        wo: m.wo,
        by: m.by,
        isKo: false,
      ),
    for (final r in koRounds)
      for (final m in r.matches)
        if (!m.bye)
          TourMatchRef(
            leagueId: id,
            matchId: m.id,
            a: m.a,
            b: m.b,
            label: r.name,
            sets: m.sets,
            wo: m.wo,
            by: m.by,
            isKo: true,
          ),
    if (koThird != null)
      TourMatchRef(
        leagueId: id,
        matchId: koThird!.id,
        a: koThird!.a,
        b: koThird!.b,
        label: 'Perebutan Juara 3',
        sets: koThird!.sets,
        wo: koThird!.wo,
        by: koThird!.by,
        isKo: true,
      ),
  ];

  TourMatchRef? refById(String matchId) => allMatchRefs.where((r) => r.matchId == matchId).firstOrNull;

  /// Hasil partai (liga/grup atau gugur) dari ref.
  Outcome? outcomeOf(TourMatchRef r) {
    if (r.isKo) {
      final m = [...koRounds.expand((x) => x.matches), ?koThird].where((x) => x.id == r.matchId).firstOrNull;
      return m == null ? null : koOutcome(m);
    }
    final m = matches.where((x) => x.id == r.matchId).firstOrNull;
    return m == null ? null : matchOutcome(m);
  }
}

/// Partai turnamen dalam bentuk seragam (grup atau gugur).
class TourMatchRef {
  const TourMatchRef({
    required this.leagueId,
    required this.matchId,
    required this.a,
    required this.b,
    required this.label,
    required this.isKo,
    this.day,
    this.sets,
    this.wo,
    this.by = '',
  });
  final String leagueId;
  final String matchId;
  final String? a;
  final String? b;
  final String label;
  final bool isKo;
  final int? day;
  final List<SetScore?>? sets;
  final String? wo;
  final String by;

  bool get ready => a != null && b != null;
  bool get started => wo != null || (sets?.any((s) => s != null) ?? false);
}

String koRoundName(int r, int total) {
  final fromEnd = total - 1 - r;
  if (fromEnd == 0) return 'Final';
  if (fromEnd == 1) return 'Semifinal';
  if (fromEnd == 2) return 'Perempat Final';
  return '${1 << (fromEnd + 1)} Besar';
}

String koFormatLabel(int bo) => switch (bo) {
  3 => 'BO3',
  2 => '2 set + agregat',
  _ => '1 set',
};

/// Teks skor set, mis. "101–87, 95–101".
String setsText(List<SetScore?>? sets, {String? wo}) {
  if (wo != null) return 'WO';
  if (sets == null) return '';
  return [for (final s in sets) s == null ? '–' : '${s.a}–${s.b}'].join(', ');
}
