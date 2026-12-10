import 'package:flutter_test/flutter_test.dart';
import 'package:skor_pcc/rules/rules.dart';

Match play(RuleSet r, List<MatchEvent> events) => Match.replay(r, events);

void main() {
  group('Aturan dasar', () {
    final r101 = RuleSet(target: 101);

    test('target 101 default balak berjalan, target 7 default gocokan', () {
      expect(RuleSet(target: 101).usesBalak, isTrue);
      expect(RuleSet(target: 7).usesBalak, isFalse);
      expect(RuleSet(target: 50).usesBalak, isTrue);
      expect(RuleSet(target: 7, usesBalak: true).usesBalak, isTrue);
      expect(RuleSet(target: 7).roundWord, 'Gocokan');
      expect(RuleSet(target: 101).title, 'Target 101 • Balak berjalan');
    });

    test('target tidak masuk akal ditolak', () {
      expect(() => RuleSet(target: 0), throwsArgumentError);
      expect(() => RuleSet(target: 10000), throwsArgumentError);
    });

    test('tidak ada tulisan ORADO atau PORDI di aturan', () {
      for (final r in [RuleSet(target: 101), RuleSet(target: 7), RuleSet(target: 33)]) {
        final all = [r.title, for (final v in r.violations) '${v.label} ${v.info} ${v.subTypes.join()}'].join(' ');
        expect(all.toUpperCase(), isNot(contains('ORADO')));
        expect(all.toUpperCase(), isNot(contains('PORDI')));
      }
    });

    test('poin putaran menambah skor, balak dan putaran naik', () {
      final m = play(r101, [const RoundScored(Team.a, 30)]);
      expect(m.state.teamA.points, 30);
      expect(m.state.balak, 1);
      expect(m.state.roundNumber, 2);
      expect(m.state.log.single.balak, 0);
    });

    test('balak berputar 0 sampai 6 lalu kembali ke 0', () {
      var m = Match.start(r101);
      final seen = <int>[];
      for (var i = 0; i < 8; i++) {
        seen.add(m.state.balak);
        m = m.apply(const RoundScored(Team.a, 1));
      }
      expect(seen, [0, 1, 2, 3, 4, 5, 6, 0]);
    });

    test('seri memberi 0 poin tapi putaran tetap naik', () {
      final m = play(r101, [const RoundDrawn()]);
      expect(m.state.teamA.points + m.state.teamB.points, 0);
      expect(m.state.balak, 1);
    });

    test('set dimenangkan saat skor mencapai atau melewati target', () {
      final m = play(r101, [const RoundScored(Team.b, 60), const RoundScored(Team.b, 41)]);
      expect(m.state.teamB.sets, 1);
      expect(m.state.setWinner, Team.b);
      expect(m.state.sets.single.pointsB, 101);
    });

    test('poin ditolak setelah set selesai sampai set berikutnya', () {
      final m = play(r101, [const RoundScored(Team.a, 120)]);
      expect(() => m.apply(const RoundScored(Team.b, 5)), throwsA(isA<RuleError>()));
      expect(() => m.apply(const RoundDrawn()), throwsA(isA<RuleError>()));
    });

    test('set berikutnya: poin 0, balak 0, jumlah set tetap, rekap tersimpan', () {
      final m = play(r101, [const RoundScored(Team.a, 40), const RoundScored(Team.b, 110), const NextSetStarted()]);
      expect([m.state.teamA.points, m.state.teamB.points, m.state.balak, m.state.roundNumber], [0, 0, 0, 1]);
      expect(m.state.teamB.sets, 1);
      final r = m.state.sets.single;
      expect([r.pointsA, r.pointsB, r.closed], [40, 110, true]);
    });

    test('set berikutnya ditolak bila set belum selesai', () {
      expect(() => play(r101, [const NextSetStarted()]), throwsA(isA<RuleError>()));
    });

    test('reset set menjaga jumlah set, reset pertandingan mengosongkan semua', () {
      var m = play(r101, [
        const RoundScored(Team.a, 101),
        const NextSetStarted(),
        const RoundScored(Team.b, 50),
        const SetReset(),
      ]);
      expect(m.state.teamA.sets, 1);
      expect(m.state.teamB.points, 0);
      m = m.apply(const MatchReset());
      expect(m.state.teamA.sets, 0);
      expect(m.state.log, isEmpty);
    });

    test('kembali ke balak 0 tanpa mengubah skor', () {
      final m = play(r101, [const RoundScored(Team.a, 10), const RoundScored(Team.a, 10), const BalakResetToZero()]);
      expect(m.state.balak, 0);
      expect(m.state.teamA.points, 20);
    });

    test('poin 0 atau negatif ditolak untuk putaran', () {
      final m = Match.start(r101);
      expect(() => m.apply(const RoundScored(Team.a, 0)), throwsA(isA<RuleError>()));
      expect(() => m.apply(const RoundScored(Team.a, -5)), throwsA(isA<RuleError>()));
    });

    test('target 7 gocokan: menang di 7', () {
      final m = play(RuleSet(target: 7), [const RoundScored(Team.a, 4), const RoundScored(Team.a, 3)]);
      expect(m.state.teamA.sets, 1);
    });
  });

  group('Pelanggaran', () {
    test('semua target memakai daftar jenis yang sama, Lainnya paling bawah', () {
      for (final t in [7, 101, 51]) {
        final r = RuleSet(target: t);
        expect(r.violations.length, 10);
        expect(r.violations.last.code, 'LAIN');
        expect(r.violations.every((v) => v.manualPoints), isTrue);
        expect(r.violations.any((v) => v.losesSet), isFalse);
      }
    });

    test('jenis dari daftar: poin diketik, keterangan boleh kosong', () {
      final m = Match.start(RuleSet(target: 101))
          .apply(const ViolationCommitted(code: 'SALAH_TURUN', offender: Team.a, points: 10));
      expect(m.state.teamB.points, 10);
      expect(
        () => Match.start(RuleSet(target: 7)).apply(const ViolationCommitted(code: 'SALAH_TURUN', offender: Team.a)),
        throwsA(isA<RuleError>()),
      );
      expect(describeLog(m.state.log.last, RuleSet(target: 101), const TeamNames()), contains('salah turun kartu'));
    });

    test('keterangan wajib, poin wajib diketik, 0 boleh sebagai peringatan', () {
      final m = Match.start(RuleSet(target: 101));
      expect(
        () => m.apply(const ViolationCommitted(code: 'LAIN', offender: Team.a, points: 5)),
        throwsA(isA<RuleError>()),
      );
      expect(
        () => m.apply(const ViolationCommitted(code: 'LAIN', offender: Team.a, points: 5, note: '  ')),
        throwsA(isA<RuleError>()),
      );
      expect(
        () => m.apply(const ViolationCommitted(code: 'LAIN', offender: Team.a, note: 'x')),
        throwsA(isA<RuleError>()),
        reason: 'poin wajib diketik',
      );
      final warn = m.apply(const ViolationCommitted(code: 'LAIN', offender: Team.a, points: 0, note: 'Main HP'));
      expect(warn.state.teamB.points, 0);
      expect(warn.state.log.single.note, 'Main HP');
      final ok = m.apply(const ViolationCommitted(code: 'LAIN', offender: Team.a, points: 50, note: 'Pass palsu'));
      expect(ok.state.teamB.points, 50);
      expect(ok.state.balak, 0, reason: 'pelanggaran tidak memajukan balak');
    });

    test('pelanggaran yang membuat skor lawan mencapai target memenangkan set', () {
      final m = play(RuleSet(target: 7), [
        const RoundScored(Team.b, 5),
        const ViolationCommitted(code: 'LAIN', offender: Team.a, points: 2, note: 'Salah turun'),
      ]);
      expect(m.state.teamB.sets, 1);
    });

    test('kode lama ditolak', () {
      expect(
        () => play(RuleSet(target: 101), [const ViolationCommitted(code: 'WRONG', offender: Team.a)]),
        throwsA(isA<RuleError>()),
      );
    });
  });

  group('Undo dan simpan', () {
    final r = RuleSet(target: 101);

    test('undo membatalkan langkah terakhir, termasuk kemenangan set', () {
      var m = play(r, [const RoundScored(Team.a, 60), const RoundScored(Team.a, 50)]);
      m = m.undo();
      expect(m.state.teamA.sets, 0);
      expect(m.state.teamA.points, 60);
    });

    test('undo setelah reset pertandingan mengembalikan semuanya', () {
      final m = play(r, [const RoundScored(Team.a, 101), const MatchReset()]).undo();
      expect(m.state.teamA.sets, 1);
    });

    test('undo tanpa langkah ditolak', () {
      expect(() => Match.start(r).undo(), throwsA(isA<RuleError>()));
    });

    test('event dan aturan bisa disimpan ke JSON dan dibaca lagi', () {
      const events = <MatchEvent>[
        RoundScored(Team.a, 30),
        RoundDrawn(),
        ViolationCommitted(code: 'LAIN', offender: Team.b, points: 1, note: 'Suara keras'),
        ViolationCommitted(code: 'LAIN', offender: Team.a, points: 0, note: 'Main HP'),
        BalakResetToZero(),
        RoundScored(Team.b, 120),
        NextSetStarted(),
        SetReset(),
      ];
      final rules = RuleSet.fromJson(r.toJson());
      final back = events.map((e) => MatchEvent.fromJson(e.toJson())).toList();
      final a = Match.replay(r, events).state;
      final b = Match.replay(rules, back).state;
      expect(
        [b.teamA.points, b.teamB.points, b.teamA.sets, b.teamB.sets, b.balak, b.log.length],
        [a.teamA.points, a.teamB.points, a.teamA.sets, a.teamB.sets, a.balak, a.log.length],
      );
      expect(b.log[3].note, 'Main HP');
      expect(RuleSet.fromJson(RuleSet(target: 7, usesBalak: true).toJson()).usesBalak, isTrue);
    });
  });

  group('Teks', () {
    test('riwayat dan rekap WhatsApp memakai nama pasangan dan keterangan', () {
      final r = RuleSet(target: 101);
      final m = play(r, [
        const RoundScored(Team.a, 60),
        const ViolationCommitted(code: 'LAIN', offender: Team.a, points: 25, note: 'Batu salah'),
        const ViolationCommitted(code: 'LAIN', offender: Team.b, points: 0, note: 'Main HP'),
        const RoundScored(Team.a, 45),
      ]);
      const names = TeamNames(a: 'Budi & Joko', b: '');
      expect(describeLog(m.state.log.first, r, names), 'Putaran 1 (Balak 0): Budi & Joko +60 poin (Total 60)');
      expect(describeLog(m.state.log[1], r, names), contains('Pasangan B +25 poin'));
      expect(describeLog(m.state.log[2], r, names), contains('Pasangan B Main HP'));
      final text = shareText(m.state, r, names, date: DateTime(2026, 12, 8));
      expect(text, contains('Target 101 • Balak berjalan\n📅 Selasa, 8 Desember 2026'));
      expect(text, contains('🏆 *Pemenang: Budi & Joko*\nSet 1 – 0'));
      expect(text, contains('Set 1:  *105* – 25  🔸'));
      expect(text, contains('• Pasangan B: Main HP (peringatan)'));
      expect(text, contains('• Budi & Joko: Batu salah (+25 untuk Pasangan B)'));
      expect(text, endsWith('_Dicatat dengan Skor PCC_'));
    });
  });

  group('Mode Balak 0–6', () {
    final r = RuleSet.balakCycle();
    List<MatchEvent> rounds(List<(Team, int)> xs) => [for (final (t, p) in xs) RoundScored(t, p)];

    test('tanpa target: poin besar tidak memenangkan set sebelum 7 putaran', () {
      final m = play(r, rounds([(Team.a, 300), (Team.b, 10), (Team.a, 5)]));
      expect(m.state.setOver, isFalse);
      expect(m.state.balak, 3);
    });

    test('setelah Balak 6, poin terbanyak menang set', () {
      final m = play(
        r,
        rounds([(Team.a, 10), (Team.b, 20), (Team.a, 10), (Team.b, 5), (Team.a, 10), (Team.b, 5), (Team.a, 1)]),
      );
      expect(m.state.setWinner, Team.a);
      expect(m.state.teamA.sets, 1);
      expect(m.state.setRecap.last.pointsA, 31);
    });

    test('seri setelah 7 putaran, lanjut ke Balak 0 lalu menang di putaran ke-8', () {
      // A 32 vs B 32 setelah 7 putaran (B dapat 7 poin dari pelanggaran A).
      var m = play(r, [
        ...rounds([(Team.a, 10), (Team.b, 10), (Team.a, 10), (Team.b, 10), (Team.a, 5), (Team.b, 5)]),
        const ViolationCommitted(code: 'SALAH_TURUN', offender: Team.a, points: 7),
        const RoundScored(Team.a, 7),
      ]);
      expect(m.state.teamA.points, 32);
      expect(m.state.teamB.points, 32);
      expect(m.state.setOver, isFalse);
      expect(m.state.balak, 0);
      expect(m.state.roundNumber, 8);
      m = m.apply(const RoundScored(Team.b, 4));
      expect(m.state.setWinner, Team.b);
      expect(m.state.setRecap.last.pointsB, 36);
    });

    test('balak tidak bisa dikembalikan ke 0, aturan tersimpan', () {
      expect(() => Match.start(r).apply(const BalakResetToZero()), throwsA(isA<RuleError>()));
      final back = RuleSet.fromJson(r.toJson());
      expect(back.byBalak, isTrue);
      expect(back.title, contains('Balak 0–6'));
    });
  });

  group('mode Skor PCC', () {
    Match run(RuleSet r, List<MatchEvent> ev) => Match.replay(r, ev);

    test('nama mode dan daftar pelanggaran', () {
      expect(RuleSet.orado().targetLabel, 'ORADO 101');
      expect(RuleSet.pordi().targetLabel, 'PORDI 7');
      expect(RuleSet.balakCycle().targetLabel, 'FKD');
      expect(RuleSet(target: 151).targetLabel, 'Target 151');
      expect(RuleSet.orado().usesBalak, isTrue);
      expect(RuleSet.pordi().usesBalak, isFalse);
      expect(RuleSet.orado().violations, same(oradoViolations));
      expect(RuleSet.pordi().violations, same(pordiViolations));
      expect(RuleSet.balakCycle().violations, same(generalViolations));
      expect(RuleSet(target: 151).violations, same(generalViolations));
      expect(RuleSet.balakCycle().officialViolations, isFalse);
    });

    test('mode tersimpan dan dibaca ulang', () {
      for (final r in [
        RuleSet.orado(),
        RuleSet.pordi(),
        RuleSet.balakCycle(),
        RuleSet(target: 151, usesBalak: false),
      ]) {
        final back = RuleSet.fromJson(r.toJson());
        expect(back.mode, r.mode);
        expect(back.target, r.target);
        expect(back.usesBalak, r.usesBalak);
      }
      // Data lama Dominox tanpa "mode" tetap terbaca.
      expect(RuleSet.fromJson({'byBalak': true}).mode, GameMode.fkd);
      expect(RuleSet.fromJson({'target': 101, 'usesBalak': true}).mode, GameMode.manual);
    });

    test('ORADO: denda tetap terisi otomatis', () {
      final m = run(RuleSet.orado(), const [ViolationCommitted(code: 'WRONG', offender: Team.a)]);
      expect(m.state.teamB.points, 25);
      expect(m.state.balak, 0);
      final p = run(RuleSet.orado(), const [ViolationCommitted(code: 'PASS4', offender: Team.b)]);
      expect(p.state.teamA.points, 50);
      expect(p.state.balak, 1, reason: 'pass palsu mengakhiri putaran');
    });

    test('ORADO: pelanggaran ringan bergantian peringatan dan +1 per set', () {
      const light = ViolationCommitted(code: 'LIGHT', offender: Team.a);
      var m = Match.start(RuleSet.orado());
      expect(m.defaultViolationPoints('LIGHT', Team.a), 0);
      m = m.apply(light);
      expect(m.state.teamB.points, 0);
      expect(m.defaultViolationPoints('LIGHT', Team.a), 1);
      m = m.apply(light);
      expect(m.state.teamB.points, 1);
      m = m.apply(light);
      expect(m.state.teamB.points, 1);
      expect(m.state.log.last.countInSet, 3);
      expect(m.lightCountInSet(Team.b), 0);
    });

    test('ORADO: pass palsu sisa ≤ 3 = kalah set', () {
      final m = run(RuleSet.orado(), const [
        RoundScored(Team.a, 40),
        ViolationCommitted(code: 'PASS3', offender: Team.a),
      ]);
      expect(m.state.setWinner, Team.b);
      expect(m.state.teamB.points, 101);
    });

    test('PORDI: 2 kartu kuning = kartu merah, kalah set', () {
      final m = run(RuleSet.pordi(), const [
        // Poin diubah kecil supaya set belum dimenangkan lewat poin.
        ViolationCommitted(code: 'P_PASS', offender: Team.a, points: 1),
        ViolationCommitted(code: 'P_MULTI', offender: Team.a, points: 1, subType: 'Sengaja'),
      ]);
      expect(m.state.setWinner, Team.b);
      expect(m.state.log.last.kind, LogKind.sanctionLoss);
      expect(m.state.log.last.violation!.code, redByTwoYellowsCode);
      expect(m.state.teamB.sets, 1);
    });

    test('PORDI: kartu kuning dihitung ulang tiap set', () {
      var m = run(RuleSet.pordi(), const [ViolationCommitted(code: 'P_PASS', offender: Team.a)]);
      expect(m.yellowCountInSet(Team.a), 1);
      m = m.apply(const SetReset());
      expect(m.yellowCountInSet(Team.a), 0);
    });

    test('FKD dan MANUAL: denda diketik sendiri', () {
      final m = run(RuleSet.balakCycle(), const [ViolationCommitted(code: 'WAKTU', offender: Team.a, points: 7)]);
      expect(m.state.teamB.points, 7);
      expect(
        () => run(RuleSet(target: 151), const [ViolationCommitted(code: 'WAKTU', offender: Team.a)]),
        throwsA(isA<RuleError>()),
      );
    });
  });
}
