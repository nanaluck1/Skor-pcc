import '../rules/rules.dart';
import 'stores.dart';

/// Rekap menang/kalah satu pasangan atau satu pemain.
class StatRecord {
  StatRecord(this.name);

  /// Nama seperti yang pertama kali ditulis.
  final String name;
  int played = 0;
  int won = 0;
  int lost = 0;
  int drawn = 0;
  int setsWon = 0;
  int setsLost = 0;

  /// Khusus pemain: kemenangan bersama tiap rekan (kunci huruf kecil).
  final Map<String, (String, int, int)> partners = {};

  /// Persen menang dari pertandingan yang ada pemenangnya atau seri.
  int get winRate => played == 0 ? 0 : (won * 100 / played).round();

  /// Rekan dengan kemenangan bersama terbanyak (nama, menang, main).
  (String, int, int)? get bestPartner {
    if (partners.isEmpty) return null;
    return partners.values.reduce((a, b) {
      if (b.$2 != a.$2) return b.$2 > a.$2 ? b : a;
      return b.$3 > a.$3 ? b : a;
    });
  }
}

class Stats {
  const Stats({required this.pairs, required this.players, required this.matches});

  final List<StatRecord> pairs;
  final List<StatRecord> players;

  /// Jumlah pertandingan yang dihitung (sudah ada set yang selesai).
  final int matches;
}

/// Pisahkan nama pasangan menjadi nama pemain: "Andi & Budi", "Andi/Budi",
/// "Andi + Budi", "Andi, Budi", "Andi dan Budi".
List<String> splitPlayers(String pair) {
  return pair
      .split(RegExp(r'\s*(?:&|/|\+|,|\s+dan\s+)\s*', caseSensitive: false))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
}

String _key(String s) => s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');

/// Hitung statistik dari riwayat. Pertandingan tanpa set selesai dilewati.
/// Nama kosong (Pasangan A/B bawaan) tidak dihitung.
Stats computeStats(Iterable<HistoryEntry> history, {DateTime? since}) {
  final pairs = <String, StatRecord>{};
  final players = <String, StatRecord>{};
  var matches = 0;

  for (final e in history) {
    final m = e.match;
    if (since != null && m.startedAt.isBefore(since)) continue;
    final s = m.state;
    final sa = s.teamA.sets, sb = s.teamB.sets;
    if (sa == 0 && sb == 0) continue;
    matches++;
    for (final team in Team.values) {
      final raw = (team == Team.a ? m.names.a : m.names.b).trim();
      if (raw.isEmpty) continue;
      final mine = team == Team.a ? sa : sb;
      final theirs = team == Team.a ? sb : sa;
      final result = mine.compareTo(theirs);

      void add(StatRecord r) {
        r.played++;
        if (result > 0) {
          r.won++;
        } else if (result < 0) {
          r.lost++;
        } else {
          r.drawn++;
        }
        r.setsWon += mine;
        r.setsLost += theirs;
      }

      add(pairs.putIfAbsent(_key(raw), () => StatRecord(raw)));

      final names = splitPlayers(raw);
      final seen = <String>{};
      for (final n in names) {
        final k = _key(n);
        if (!seen.add(k)) continue;
        final r = players.putIfAbsent(k, () => StatRecord(n));
        add(r);
        for (final other in names) {
          final ok = _key(other);
          if (ok == k) continue;
          final prev = r.partners[ok];
          r.partners[ok] = (prev?.$1 ?? other, (prev?.$2 ?? 0) + (result > 0 ? 1 : 0), (prev?.$3 ?? 0) + 1);
        }
      }
    }
  }

  int order(StatRecord a, StatRecord b) {
    if (b.won != a.won) return b.won.compareTo(a.won);
    if (b.winRate != a.winRate) return b.winRate.compareTo(a.winRate);
    return a.name.toLowerCase().compareTo(b.name.toLowerCase());
  }

  return Stats(
    pairs: pairs.values.toList()..sort(order),
    players: players.values.toList()..sort(order),
    matches: matches,
  );
}
