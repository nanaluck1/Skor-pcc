import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skor_pcc/app/match_controller.dart';
import 'package:skor_pcc/app/stats.dart';
import 'package:skor_pcc/app/stores.dart';
import 'package:skor_pcc/rules/rules.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// Pertandingan target 7: [winner] menang satu set.
  MatchController game(String a, String b, Team? winner, DateTime at) {
    var m = Match.start(RuleSet(target: 7));
    if (winner != null) m = m.apply(RoundScored(winner, 7));
    return MatchController(
      m,
      TeamNames(a: a, b: b),
      startedAt: at,
    );
  }

  HistoryEntry entry(MatchController m) => HistoryEntry(id: m.id, savedAt: m.startedAt, match: m);

  test('pisah nama pemain dari nama pasangan', () {
    expect(splitPlayers('Andi & Budi'), ['Andi', 'Budi']);
    expect(splitPlayers('Andi/Budi'), ['Andi', 'Budi']);
    expect(splitPlayers('andi dan budi'), ['andi', 'budi']);
    expect(splitPlayers('Macan Tutul'), ['Macan Tutul']);
  });

  test('statistik pasangan dan pemain, rekan terbaik, pertandingan kosong dilewati', () {
    final h = [
      entry(game('Andi & Budi', 'Cici & Dodi', Team.a, DateTime(2026, 12, 1))),
      entry(game('andi & budi', 'Cici & Eko', Team.a, DateTime(2026, 12, 2))),
      entry(game('Andi & Cici', 'Budi & Dodi', Team.b, DateTime(2026, 12, 3))),
      entry(game('Andi & Budi', 'Cici & Dodi', null, DateTime(2026, 12, 4))), // belum ada set
    ];
    final s = computeStats(h);
    expect(s.matches, 3);
    final ab = s.pairs.first;
    expect(ab.name, 'Andi & Budi');
    expect((ab.played, ab.won, ab.lost), (2, 2, 0));

    final budi = s.players.firstWhere((r) => r.name.toLowerCase() == 'budi');
    expect((budi.played, budi.won, budi.lost), (3, 3, 0));
    expect(budi.bestPartner!.$1.toLowerCase(), 'andi');
    expect(budi.bestPartner!.$2, 2);
    final andi = s.players.firstWhere((r) => r.name == 'Andi');
    expect((andi.played, andi.won, andi.lost, andi.winRate), (3, 2, 1, 67));

    final recent = computeStats(h, since: DateTime(2026, 12, 3));
    expect(recent.matches, 1);
  });

  test('cadangan: ekspor lalu pulihkan di HP lain, tanpa dobel', () async {
    final m1 = game('Andi & Budi', 'Cici & Dodi', Team.a, DateTime(2026, 12, 1));
    final m2 = game('Eko & Fani', 'Gita & Hadi', Team.b, DateTime(2026, 12, 2));
    await HistoryStore.add(m1);
    await HistoryStore.add(m2);
    await PlayerStore.remember(['Andi & Budi', 'Cici & Dodi']);
    final file = await Backup.export();

    // HP baru: sudah ada satu pertandingan lain dan satu yang sama.
    SharedPreferences.setMockInitialValues({});
    final m3 = game('X & Y', 'Z & W', Team.a, DateTime(2026, 12, 5));
    await HistoryStore.add(m3);
    await HistoryStore.add(m1);
    await PlayerStore.remember(['X & Y']);

    final r = await Backup.restore(file);
    expect(r.matchesInFile, 2);
    expect(r.matchesAdded, 1);
    expect(r.playersAdded, 2);
    final list = await HistoryStore.list();
    expect(list.map((e) => e.id), unorderedEquals([m3.id, m2.id, m1.id]));
    expect(await PlayerStore.list(), ['X & Y', 'Andi & Budi', 'Cici & Dodi']);

    // Dipulihkan lagi: tidak ada yang bertambah.
    final again = await Backup.restore(file);
    expect(again.matchesAdded, 0);
  });

  test('cadangan: file lain ditolak', () async {
    expect(() => Backup.restore('bukan json'), throwsFormatException);
    expect(() => Backup.restore('{"app":"lain","history":[]}'), throwsFormatException);
  });
}
