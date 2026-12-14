import 'violations.dart';

/// Mode permainan Skor PCC.
enum GameMode {
  /// ORADO: target 101, balak berjalan, pelanggaran resmi PCC.
  orado,

  /// PORDI: target 7, gocokan, pelanggaran resmi PB PORDI.
  pordi,

  /// FKD: Balak 0–6 (7 putaran), poin terbanyak menang.
  fkd,

  /// Target diketik sendiri.
  manual;

  String get label => switch (this) {
    GameMode.orado => 'ORADO',
    GameMode.pordi => 'PORDI',
    GameMode.fkd => 'FKD',
    GameMode.manual => 'MANUAL',
  };
}

/// Aturan satu pertandingan: mode, target poin, dan cara main.
class RuleSet {
  /// Target diketik sendiri (mode MANUAL).
  RuleSet({required this.target, bool? usesBalak}) : usesBalak = usesBalak ?? target != 7, mode = GameMode.manual {
    if (target < 1 || target > 9999) {
      throw ArgumentError.value(target, 'target', 'Target harus 1 sampai 9999');
    }
  }

  /// ORADO 101: balak berjalan 0–6.
  RuleSet.orado() : target = 101, usesBalak = true, mode = GameMode.orado;

  /// PORDI 7: gocokan.
  RuleSet.pordi() : target = 7, usesBalak = false, mode = GameMode.pordi;

  /// FKD (Balak 0–6): satu set = Balak 0 sampai 6 (7 putaran), tanpa target.
  /// Poin terbanyak menang. Bila seri, lanjut dari Balak 0 dan pasangan yang
  /// unggul di akhir putaran berikutnya langsung menang.
  RuleSet.balakCycle() : target = 0, usesBalak = true, mode = GameMode.fkd;

  factory RuleSet.forMode(GameMode mode, {int? target}) => switch (mode) {
    GameMode.orado => RuleSet.orado(),
    GameMode.pordi => RuleSet.pordi(),
    GameMode.fkd => RuleSet.balakCycle(),
    GameMode.manual => RuleSet(target: target!),
  };

  /// Jumlah putaran satu set di mode FKD.
  static const cycleRounds = 7;

  final GameMode mode;
  final int target;

  /// true = balak berjalan 0 sampai 6; false = gocokan saja.
  final bool usesBalak;

  /// true = mode FKD (tanpa target poin).
  bool get byBalak => mode == GameMode.fkd;

  /// ORADO dan PORDI memakai daftar pelanggaran resmi dengan poin tetap.
  bool get officialViolations => mode == GameMode.orado || mode == GameMode.pordi;

  List<ViolationDef> get violations => switch (mode) {
    GameMode.orado => oradoViolations,
    GameMode.pordi => pordiViolations,
    _ => generalViolations,
  };

  /// "Putaran" (balak berjalan) atau "Gocokan".
  String get roundWord => usesBalak ? 'Putaran' : 'Gocokan';

  /// Poin di atas angka ini perlu dikonfirmasi dulu.
  int get bigValueThreshold => byBalak ? 150 : (target <= 20 ? target : 150);

  /// Nama singkat: "ORADO 101", "PORDI 7", "FKD", "Target 151".
  String get targetLabel => switch (mode) {
    GameMode.orado => 'ORADO 101',
    GameMode.pordi => 'PORDI 7',
    GameMode.fkd => 'FKD',
    GameMode.manual => 'Target $target',
  };

  String get title => switch (mode) {
    GameMode.orado => 'ORADO 101 • Balak berjalan',
    GameMode.pordi => 'PORDI 7 • Gocokan',
    GameMode.fkd => 'FKD • Balak 0–6, poin terbanyak menang',
    GameMode.manual => 'Target $target • ${usesBalak ? 'Balak berjalan' : 'Gocokan'}',
  };

  ViolationDef? violation(String code) {
    if (code == redByTwoYellowsCode && mode == GameMode.pordi) return redByTwoYellows;
    for (final v in violations) {
      if (v.code == code) return v;
    }
    return null;
  }

  Map<String, Object?> toJson() => switch (mode) {
    GameMode.manual => {'mode': 'manual', 'target': target, 'usesBalak': usesBalak},
    _ => {'mode': mode.name},
  };

  static RuleSet fromJson(Map<String, Object?> j) {
    if (j['byBalak'] == true) return RuleSet.balakCycle();
    final mode = GameMode.values.where((m) => m.name == j['mode']).firstOrNull ?? GameMode.manual;
    if (mode != GameMode.manual) return RuleSet.forMode(mode);
    return RuleSet(target: j['target']! as int, usesBalak: j['usesBalak'] as bool?);
  }
}
