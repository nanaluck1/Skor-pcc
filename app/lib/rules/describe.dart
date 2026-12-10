import 'events.dart';
import 'match_state.dart';
import 'rule_set.dart';
import 'violations.dart';

/// Nama tampilan kedua pasangan.
class TeamNames {
  const TeamNames({this.a = '', this.b = ''});
  final String a;
  final String b;
  String of(Team t) {
    final n = (t == Team.a ? a : b).trim();
    return n.isNotEmpty ? n : (t == Team.a ? 'Pasangan A' : 'Pasangan B');
  }
}

/// Kalimat riwayat dalam bahasa Indonesia.
String describeLog(LogEntry e, RuleSet rules, TeamNames names) {
  final where = rules.usesBalak
      ? '${rules.roundWord} ${e.roundNumber} (Balak ${e.balak})'
      : '${rules.roundWord} ${e.roundNumber}';
  final team = e.team == null ? '' : names.of(e.team!);
  final offender = e.offender == null ? '' : names.of(e.offender!);
  switch (e.kind) {
    case LogKind.round:
      return '$where: $team +${e.points} poin (Total ${e.total})';
    case LogKind.draw:
      return '$where: Seri (0 poin)';
    case LogKind.balakZero:
      return 'Giliran jalan dikembalikan ke Balak 0 (${rules.roundWord} ${e.roundNumber})';
    case LogKind.nextSet:
      return 'Set baru dimulai${rules.usesBalak ? ' dari Balak 0' : ''}';
    case LogKind.resetSet:
      return 'Set diulang dari 0 poin${rules.usesBalak ? ' dan Balak 0' : ''}';
    case LogKind.setWon:
      return rules.byBalak
          ? '$team unggul dengan ${e.total} poin dan memenangkan set ke-${e.setNumber}'
          : '$team mencapai ${e.total} poin dan memenangkan set ke-${e.setNumber}';
    case LogKind.sanctionLoss:
      final v = e.violation!;
      final reason = _reason(v, e);
      final raised = e.points > 0 ? ', skor $team naik ke ${e.total}' : '';
      return 'Pelanggaran ($where): $offender kalah set karena $reason. '
          '$team memenangkan set ke-${e.setNumber}$raised';
    case LogKind.violation:
      final v = e.violation!;
      final pts = e.points > 0 ? '+${e.points} poin' : 'peringatan, 0 poin';
      final manual = e.manualPoints ? ', poin diubah manual' : '';
      final n = e.countInSet;
      final count = n == null
          ? ''
          : v.card == ViolationCard.yellow
          ? ' (kartu kuning ke-$n)'
          : ' (pelanggaran ringan ke-$n)';
      final effect = switch (v.effect) {
        ViolationEffect.endRound => '. ${rules.roundWord} berakhir',
        ViolationEffect.reshuffle => '. Gocok ulang',
        _ => '',
      };
      return 'Pelanggaran ($where): $offender ${_reason(v, e)}$count$manual. '
          '$team $pts (Total ${e.total})$effect';
  }
}

String _reason(ViolationDef v, LogEntry e) {
  final parts = <String>[
    if (!v.requiresNote) v.label.toLowerCase(),
    if (e.subType != null) e.subType!,
    if (e.note != null && e.note!.isNotEmpty) e.note!,
  ];
  return parts.isEmpty ? v.label.toLowerCase() : parts.join(': ');
}

const _months = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

/// Contoh: 8 Desember 2026.
String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Contoh: 8 Des 2026, 14.05.
String formatDateTimeShort(DateTime d) =>
    '${d.day} ${_months[d.month - 1].substring(0, 3)} ${d.year}, '
    '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';

const _weekdays = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];

/// Contoh: Selasa, 9 Desember 2026.
String formatDayDate(DateTime d) => '${_weekdays[d.weekday - 1]}, ${formatDate(d)}';

/// Teks rekap untuk dibagikan ke WhatsApp.
String shareText(MatchState s, RuleSet rules, TeamNames names, {DateTime? date}) {
  final d = date ?? DateTime.now();
  final a = names.of(Team.a), bName = names.of(Team.b);
  String dot(Team t) => t == Team.a ? '🔸' : '🔹';
  final b = StringBuffer()
    ..writeln('🎲 *SKOR PCC*')
    ..writeln(rules.title)
    ..writeln('📅 ${formatDayDate(d)}')
    ..writeln()
    ..writeln('🔸 *$a*  vs  🔹 *$bName*')
    ..writeln();

  final sa = s.teamA.sets, sb = s.teamB.sets;
  final running = s.hasRunningSet;
  if (sa != sb) {
    final w = sa > sb ? Team.a : Team.b;
    b.writeln(
      running
          ? '${dot(w)} *${names.of(w)}* unggul sementara, set $sa – $sb'
          : '🏆 *Pemenang: ${names.of(w)}*\nSet $sa – $sb',
    );
  } else if (sa > 0) {
    b.writeln(running ? '🤝 Set sementara imbang $sa – $sb' : '🤝 *Seri*, set $sa – $sb');
  } else {
    b.writeln('⏳ Set pertama masih berjalan');
  }

  final recap = s.setRecap;
  if (recap.isNotEmpty || running) {
    b
      ..writeln()
      ..writeln('📋 *Rincian set*');
    for (var i = 0; i < recap.length; i++) {
      final r = recap[i];
      final pa = r.winner == Team.a ? '*${r.pointsA}*' : '${r.pointsA}';
      final pb = r.winner == Team.b ? '*${r.pointsB}*' : '${r.pointsB}';
      b.writeln('Set ${i + 1}:  $pa – $pb  ${dot(r.winner)}');
    }
    if (running) {
      b.writeln('Set ${recap.length + 1}:  ${s.teamA.points} – ${s.teamB.points}  _(berjalan)_');
    }
  }

  final fouls = [
    for (final e in s.log)
      if (e.kind == LogKind.violation || e.kind == LogKind.sanctionLoss) e,
  ];
  if (fouls.isNotEmpty) {
    b
      ..writeln()
      ..writeln('⚠️ *Pelanggaran*');
    for (final e in fouls) {
      final result = e.kind == LogKind.sanctionLoss
          ? 'kalah set'
          : (e.points > 0 ? '+${e.points} untuk ${names.of(e.team!)}' : 'peringatan');
      b.writeln('• ${names.of(e.offender!)}: ${_reason(e.violation!, e)} ($result)');
    }
  }
  b
    ..writeln()
    ..write('_Dicatat dengan Skor PCC_');
  return b.toString();
}
