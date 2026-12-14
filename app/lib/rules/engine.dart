import 'events.dart';
import 'match_state.dart';
import 'rule_set.dart';
import 'violations.dart';

/// Aksi ditolak karena tidak sesuai aturan. [message] siap ditampilkan.
class RuleError implements Exception {
  const RuleError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Pertandingan = aturan + daftar event. Keadaan dihitung dari event.
class Match {
  Match._(this.rules, List<MatchEvent> events, this.state) : events = List.unmodifiable(events);

  factory Match.start(RuleSet rules) => Match._(rules, const [], const MatchState());

  /// Bangun ulang dari event tersimpan.
  factory Match.replay(RuleSet rules, Iterable<MatchEvent> events) {
    var m = Match.start(rules);
    for (final e in events) {
      m = m.apply(e);
    }
    return m;
  }

  final RuleSet rules;
  final List<MatchEvent> events;
  final MatchState state;

  /// Terapkan satu aksi. Melempar [RuleError] bila tidak sah.
  Match apply(MatchEvent event) => Match._(rules, [...events, event], reduce(rules, state, event));

  bool get canUndo => events.isNotEmpty;

  /// Batalkan aksi terakhir.
  Match undo() {
    if (events.isEmpty) throw const RuleError('Tidak ada langkah untuk dibatalkan.');
    return Match.replay(rules, events.sublist(0, events.length - 1));
  }

  /// Poin standar pelanggaran [code] oleh [offender] saat ini, atau null bila
  /// poinnya harus diketik / pelanggaran membuat kalah set.
  int? defaultViolationPoints(String code, [Team offender = Team.a]) {
    final def = rules.violation(code);
    if (def == null || def.losesSet || def.manualPoints) return null;
    return _defaultPoints(def, state, offender);
  }

  /// Jumlah pelanggaran ringan ORADO [offender] di set berjalan.
  int lightCountInSet(Team offender) => _lightCount(state, offender);

  /// Jumlah kartu kuning PORDI [offender] di set berjalan.
  int yellowCountInSet(Team offender) => _yellowCount(state, offender);
}

MatchState reduce(RuleSet rules, MatchState s, MatchEvent e) {
  final base = s;
  return switch (e) {
    RoundScored() => _round(rules, base, e),
    RoundDrawn() => _checkBalakCycleWin(rules, _draw(base)),
    ViolationCommitted() => _violation(rules, base, e),
    NextSetStarted() => _nextSet(base),
    SetReset() => _resetSet(base),
    MatchReset() => const MatchState(),
    BalakResetToZero() when rules.byBalak => throw const RuleError('Di mode Balak 0–6 urutan balak tidak bisa diubah.'),
    BalakResetToZero() => base.copyWith(
      balak: 0,
      log: [
        ...base.log,
        LogEntry(kind: LogKind.balakZero, roundNumber: base.roundNumber, balak: base.balak),
      ],
    ),
  };
}

const _setOverMessage = 'Set ini sudah selesai. Mulai set berikutnya dulu.';
const maxPoints = 999;

MatchState _round(RuleSet rules, MatchState s, RoundScored e) {
  if (s.setOver) throw const RuleError(_setOverMessage);
  if (e.points <= 0) throw const RuleError('Masukkan angka poin lebih dari 0.');
  if (e.points > maxPoints) throw const RuleError('Poin maksimal $maxPoints.');
  final prev = s.score(e.team);
  final total = prev.points + e.points;
  var next = s
      .withScore(e.team, prev.copyWith(points: total))
      .copyWith(
        balak: (s.balak + 1) % 7,
        roundNumber: s.roundNumber + 1,
        log: [
          ...s.log,
          LogEntry(
            kind: LogKind.round,
            roundNumber: s.roundNumber,
            balak: s.balak,
            team: e.team,
            points: e.points,
            total: total,
          ),
        ],
      );
  if (rules.byBalak) return _checkBalakCycleWin(rules, next);
  return _checkSetWin(rules, next, e.team, prev.points);
}

MatchState _draw(MatchState s) {
  if (s.setOver) throw const RuleError(_setOverMessage);
  return s.copyWith(
    balak: (s.balak + 1) % 7,
    roundNumber: s.roundNumber + 1,
    log: [
      ...s.log,
      LogEntry(kind: LogKind.draw, roundNumber: s.roundNumber, balak: s.balak),
    ],
  );
}

MatchState _violation(RuleSet rules, MatchState s, ViolationCommitted e) {
  final def = rules.violation(e.code);
  if (def == null) throw RuleError('Pelanggaran "${e.code}" tidak ada di aturan ini.');
  if (s.setOver) throw const RuleError(_setOverMessage);
  if (e.subType != null && !def.subTypes.contains(e.subType)) {
    throw RuleError('Jenis "${e.subType}" tidak ada untuk ${def.short}.');
  }
  final note = e.note?.trim();
  if (def.requiresNote && (note == null || note.isEmpty)) {
    throw const RuleError('Tulis keterangan pelanggarannya.');
  }
  final recvTeam = e.offender.other;

  if (def.losesSet) {
    return _awardSetBySanction(rules, s, recvTeam, e, def);
  }

  final defPts = def.manualPoints ? null : _defaultPoints(def, s, e.offender);
  final pts = e.points ?? defPts;
  if (pts == null) throw const RuleError('Masukkan poin pelanggaran.');
  if (pts < 0) throw const RuleError('Poin tidak boleh negatif.');
  if (pts > maxPoints) throw const RuleError('Poin maksimal $maxPoints.');

  final prev = s.score(recvTeam);
  final total = prev.points + pts;
  int? count;
  if (def.alternatingWarning) count = _lightCount(s, e.offender) + 1;
  if (def.card == ViolationCard.yellow) count = _yellowCount(s, e.offender) + 1;
  final endsRound = def.effect == ViolationEffect.endRound;
  var next = s
      .withScore(recvTeam, prev.copyWith(points: total))
      .copyWith(
        balak: endsRound ? (s.balak + 1) % 7 : s.balak,
        roundNumber: endsRound ? s.roundNumber + 1 : s.roundNumber,
        log: [
          ...s.log,
          LogEntry(
            kind: LogKind.violation,
            roundNumber: s.roundNumber,
            balak: s.balak,
            team: recvTeam,
            points: pts,
            total: total,
            violation: def,
            offender: e.offender,
            subType: e.subType,
            note: note,
            countInSet: count,
            manualPoints: defPts != null && pts != defPts,
          ),
        ],
      );
  if (rules.byBalak) return endsRound ? _checkBalakCycleWin(rules, next) : next;
  if (pts > 0) next = _checkSetWin(rules, next, recvTeam, prev.points);

  // PORDI: kartu kuning ke-2 (ke-4, ...) dalam satu set = kartu merah, kalah set.
  if (def.card == ViolationCard.yellow && count!.isEven && !next.setOver) {
    next = _awardSetBySanction(
      rules,
      next,
      recvTeam,
      ViolationCommitted(code: redByTwoYellowsCode, offender: e.offender),
      redByTwoYellows,
    );
  }
  return next;
}

/// Pelanggar kalah set: skor lawan dinaikkan ke target (bila belum) dan
/// lawan mendapat satu set.
MatchState _awardSetBySanction(RuleSet rules, MatchState s, Team recvTeam, ViolationCommitted e, ViolationDef def) {
  final recv = s.score(recvTeam);
  final raised = recv.points < rules.target ? rules.target : recv.points;
  final sets = recv.sets + 1;
  final next = s.withScore(recvTeam, recv.copyWith(points: raised, sets: sets));
  return next.copyWith(
    sets: [
      ...s.sets,
      SetResult(
        pointsA: next.teamA.points,
        pointsB: next.teamB.points,
        winner: recvTeam,
        target: rules.target,
        sanctionCode: def.code,
      ),
    ],
    log: [
      ...s.log,
      LogEntry(
        kind: LogKind.sanctionLoss,
        roundNumber: s.roundNumber,
        balak: s.balak,
        team: recvTeam,
        points: raised - recv.points,
        total: raised,
        violation: def,
        offender: e.offender,
        subType: e.subType,
        note: e.note?.trim(),
        setNumber: sets,
      ),
    ],
  );
}

/// Set dimenangkan saat skor pertama kali melewati target.
MatchState _checkSetWin(RuleSet rules, MatchState s, Team team, int prevPoints) {
  final t = s.score(team);
  if (s.setOver || t.points < rules.target || prevPoints >= rules.target) return s;
  return _awardSet(rules, s, team);
}

/// Mode Balak 0–6: setelah 7 putaran, pasangan dengan poin terbanyak menang.
/// Bila seri, dicek lagi di akhir setiap putaran berikutnya.
MatchState _checkBalakCycleWin(RuleSet rules, MatchState s) {
  if (!rules.byBalak || s.setOver) return s;
  final played = s.roundNumber - 1;
  if (played < RuleSet.cycleRounds) return s;
  final a = s.teamA.points, b = s.teamB.points;
  if (a == b) return s;
  return _awardSet(rules, s, a > b ? Team.a : Team.b);
}

MatchState _awardSet(RuleSet rules, MatchState s, Team team) {
  final t = s.score(team);
  final sets = t.sets + 1;
  final next = s.withScore(team, t.copyWith(sets: sets));
  return next.copyWith(
    sets: [
      ...s.sets,
      SetResult(pointsA: next.teamA.points, pointsB: next.teamB.points, winner: team, target: rules.target),
    ],
    log: [
      ...s.log,
      LogEntry(
        kind: LogKind.setWon,
        roundNumber: s.roundNumber,
        balak: s.balak,
        team: team,
        total: t.points,
        setNumber: sets,
      ),
    ],
  );
}

List<SetResult> _closeOpenSet(MatchState s) => [
  for (final r in s.sets) r.closed ? r : r.copyWith(pointsA: s.teamA.points, pointsB: s.teamB.points, closed: true),
];

MatchState _nextSet(MatchState s) {
  if (!s.setOver) throw const RuleError('Set belum selesai.');
  return _clearSet(s, LogKind.nextSet);
}

MatchState _resetSet(MatchState s) => _clearSet(s, LogKind.resetSet);

MatchState _clearSet(MatchState s, LogKind kind) => MatchState(
  teamA: s.teamA.copyWith(points: 0),
  teamB: s.teamB.copyWith(points: 0),
  balak: 0,
  roundNumber: 1,
  sets: _closeOpenSet(s),
  log: [
    ...s.log,
    LogEntry(kind: kind, roundNumber: s.roundNumber, balak: s.balak),
  ],
);

/// Hitung pelanggaran [offender] di set berjalan (sejak set baru / reset set).
int _countInSet(MatchState s, Team offender, bool Function(ViolationDef) test) {
  var c = 0;
  for (final entry in s.log.reversed) {
    if (entry.kind == LogKind.nextSet || entry.kind == LogKind.resetSet) break;
    final v = entry.violation;
    if (entry.kind == LogKind.violation && entry.offender == offender && v != null && test(v)) c++;
  }
  return c;
}

int _lightCount(MatchState s, Team offender) => _countInSet(s, offender, (v) => v.alternatingWarning);

int _yellowCount(MatchState s, Team offender) => _countInSet(s, offender, (v) => v.card == ViolationCard.yellow);

int _defaultPoints(ViolationDef def, MatchState s, Team offender) {
  if (def.alternatingWarning) return (_lightCount(s, offender) + 1).isEven ? def.points : 0;
  return def.points;
}
