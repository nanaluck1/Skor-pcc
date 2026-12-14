import 'events.dart';
import 'violations.dart';

/// Hasil satu set. [closed] = set sudah ditutup dengan "set berikutnya"
/// atau "reset set"; selama belum, skornya mengikuti skor berjalan.
class SetResult {
  const SetResult({
    required this.pointsA,
    required this.pointsB,
    required this.winner,
    required this.target,
    this.sanctionCode,
    this.closed = false,
  });

  final int pointsA;
  final int pointsB;
  final Team winner;
  final int target;
  final String? sanctionCode;
  final bool closed;

  SetResult copyWith({int? pointsA, int? pointsB, bool? closed}) => SetResult(
    pointsA: pointsA ?? this.pointsA,
    pointsB: pointsB ?? this.pointsB,
    winner: winner,
    target: target,
    sanctionCode: sanctionCode,
    closed: closed ?? this.closed,
  );
}

enum LogKind { round, draw, violation, sanctionLoss, setWon, nextSet, resetSet, balakZero }

/// Satu baris riwayat. Nama tim tidak disimpan di sini, supaya ganti nama
/// pasangan langsung berlaku di seluruh riwayat.
class LogEntry {
  const LogEntry({
    required this.kind,
    required this.roundNumber,
    required this.balak,
    this.team,
    this.points = 0,
    this.total,
    this.violation,
    this.offender,
    this.subType,
    this.note,
    this.setNumber,
    this.countInSet,
    this.manualPoints = false,
  });

  final LogKind kind;
  final int roundNumber;

  /// Balak yang dimainkan saat kejadian.
  final int balak;

  /// Tim yang menerima poin / menang.
  final Team? team;
  final int points;
  final int? total;
  final ViolationDef? violation;
  final Team? offender;
  final String? subType;

  /// Keterangan pelanggaran dari pencatat.
  final String? note;

  /// Untuk [LogKind.setWon]: set ke-berapa yang dimenangkan tim itu.
  final int? setNumber;

  /// Pelanggaran ringan ORADO / kartu kuning PORDI ke-berapa di set ini.
  final int? countInSet;

  /// Poin pelanggaran diubah dari standar.
  final bool manualPoints;
}

class TeamScore {
  const TeamScore({this.points = 0, this.sets = 0});
  final int points;
  final int sets;
  TeamScore copyWith({int? points, int? sets}) => TeamScore(points: points ?? this.points, sets: sets ?? this.sets);
}

class MatchState {
  const MatchState({
    this.teamA = const TeamScore(),
    this.teamB = const TeamScore(),
    this.balak = 0,
    this.roundNumber = 1,
    this.sets = const [],
    this.log = const [],
  });

  final TeamScore teamA;
  final TeamScore teamB;

  /// Balak yang sedang dijalankan, 0 sampai 6.
  final int balak;
  final int roundNumber;
  final List<SetResult> sets;
  final List<LogEntry> log;

  TeamScore score(Team t) => t == Team.a ? teamA : teamB;

  /// Set sudah dimenangkan dan menunggu "set berikutnya".
  bool get setOver => sets.isNotEmpty && !sets.last.closed;

  Team? get setWinner => setOver ? sets.last.winner : null;

  /// Rekap set dengan skor terbaru untuk set yang masih terbuka.
  List<SetResult> get setRecap => [
    for (final s in sets) s.closed ? s : s.copyWith(pointsA: teamA.points, pointsB: teamB.points),
  ];

  /// Ada poin di set yang belum dimenangkan siapa pun.
  bool get hasRunningSet => !setOver && (teamA.points > 0 || teamB.points > 0);

  MatchState copyWith({
    TeamScore? teamA,
    TeamScore? teamB,
    int? balak,
    int? roundNumber,
    List<SetResult>? sets,
    List<LogEntry>? log,
  }) => MatchState(
    teamA: teamA ?? this.teamA,
    teamB: teamB ?? this.teamB,
    balak: balak ?? this.balak,
    roundNumber: roundNumber ?? this.roundNumber,
    sets: sets ?? this.sets,
    log: log ?? this.log,
  );

  MatchState withScore(Team t, TeamScore s) => t == Team.a ? copyWith(teamA: s) : copyWith(teamB: s);
}
