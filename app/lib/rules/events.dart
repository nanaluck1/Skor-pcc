/// Setiap aksi pencatat skor disimpan sebagai satu event. Keadaan pertandingan
/// dihitung ulang dari daftar event, sehingga Undo cukup membuang event terakhir.
library;

enum Team {
  a,
  b;

  Team get other => this == Team.a ? Team.b : Team.a;
  String get key => this == Team.a ? 'A' : 'B';
  static Team fromKey(String k) => k == 'A' ? Team.a : Team.b;
}

sealed class MatchEvent {
  const MatchEvent();

  Map<String, Object?> toJson();

  static MatchEvent fromJson(Map<String, Object?> j) {
    final type = j['type'];
    return switch (type) {
      'round' => RoundScored(Team.fromKey(j['team']! as String), j['points']! as int),
      'draw' => const RoundDrawn(),
      'violation' => ViolationCommitted(
        code: j['code']! as String,
        offender: Team.fromKey(j['offender']! as String),
        points: j['points'] as int?,
        subType: j['sub'] as String?,
        note: j['note'] as String?,
      ),
      'nextSet' => const NextSetStarted(),
      'resetSet' => const SetReset(),
      'resetMatch' => const MatchReset(),
      'balak0' => const BalakResetToZero(),
      _ => throw FormatException('Event tidak dikenal: $type'),
    };
  }
}

/// Poin putaran/gocokan untuk tim yang menang.
class RoundScored extends MatchEvent {
  const RoundScored(this.team, this.points);
  final Team team;
  final int points;
  @override
  Map<String, Object?> toJson() => {'type': 'round', 'team': team.key, 'points': points};
}

/// Putaran seri: 0 poin, balak tetap naik.
class RoundDrawn extends MatchEvent {
  const RoundDrawn();
  @override
  Map<String, Object?> toJson() => {'type': 'draw'};
}

/// Pelanggaran oleh [offender]; poin masuk ke tim lawan.
/// [points] = poin yang benar-benar diberikan (boleh beda dari standar);
/// null untuk sanksi kalah set atau untuk memakai poin standar.
/// [note] = keterangan dari pencatat.
class ViolationCommitted extends MatchEvent {
  const ViolationCommitted({required this.code, required this.offender, this.points, this.subType, this.note});
  final String code;
  final Team offender;
  final int? points;
  final String? subType;
  final String? note;
  @override
  Map<String, Object?> toJson() => {
    'type': 'violation',
    'code': code,
    'offender': offender.key,
    if (points != null) 'points': points,
    if (subType != null) 'sub': subType,
    if (note != null) 'note': note,
  };
}

/// Mulai set berikutnya: poin 0, balak 0, jumlah set tetap.
class NextSetStarted extends MatchEvent {
  const NextSetStarted();
  @override
  Map<String, Object?> toJson() => {'type': 'nextSet'};
}

/// Ulang set berjalan dari 0 poin dan balak 0; jumlah set tetap.
class SetReset extends MatchEvent {
  const SetReset();
  @override
  Map<String, Object?> toJson() => {'type': 'resetSet'};
}

/// Ulang seluruh pertandingan.
class MatchReset extends MatchEvent {
  const MatchReset();
  @override
  Map<String, Object?> toJson() => {'type': 'resetMatch'};
}

/// Kembalikan giliran jalan ke balak 0 tanpa mengubah skor.
class BalakResetToZero extends MatchEvent {
  const BalakResetToZero();
  @override
  Map<String, Object?> toJson() => {'type': 'balak0'};
}
