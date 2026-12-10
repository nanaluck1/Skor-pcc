import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skor_pcc/app/theme.dart';
import 'package:skor_pcc/turnamen/api.dart';
import 'package:skor_pcc/turnamen/league.dart';
import 'package:skor_pcc/turnamen/share_tour.dart';
import 'package:skor_pcc/turnamen/store.dart';
import 'package:skor_pcc/turnamen/turnamen_screen.dart';

Map<String, Object?> grupRow() => {
  'id': 'T1',
  'updated_at': '2026-12-10T10:00:00Z',
  'data': {
    'name': 'Liga Antar Pos',
    'type': 'GRUP',
    'format': 2,
    'advance': 2,
    'koBestOf': 3,
    'teams': [
      for (final (id, n) in [('a', 'Andi / Budi'), ('b', 'Coki / Dedi'), ('c', 'Eko / Fajar'), ('d', 'Gani / Heri')])
        {'id': id, 'name': n},
    ],
    'groups': [
      {
        'id': 'A',
        'teamIds': ['a', 'b', 'c', 'd'],
      },
    ],
    'dayDates': {'1': '2026-12-12'},
    'matches': [
      // a 2-0 b, c 1-1 d, a 1-1 c, b vs d belum
      {
        'id': 'm1',
        'day': 1,
        'group': 'A',
        'home': 'a',
        'away': 'b',
        'sets': [
          [101, 80],
          [101, 95],
        ],
      },
      {
        'id': 'm2',
        'day': 1,
        'group': 'A',
        'home': 'c',
        'away': 'd',
        'sets': [
          [101, 70],
          [60, 101],
        ],
      },
      {
        'id': 'm3',
        'day': 2,
        'group': 'A',
        'home': 'a',
        'away': 'c',
        'sets': [
          [90, 101],
          [101, 99],
        ],
      },
      {'id': 'm4', 'day': 2, 'group': 'A', 'home': 'b', 'away': 'd', 'sets': null, 'wo': null},
    ],
    'ko': {
      'rounds': [
        [
          {
            'id': 'k1',
            'a': 'a',
            'b': 'd',
            'sets': [
              [101, 50],
              [80, 101],
              [101, 99],
            ],
          },
          {
            'id': 'k2',
            'a': 'c',
            'b': 'b',
            'sets': [
              [101, 50],
            ],
          },
        ],
        [
          {'id': 'k3', 'a': 'a', 'b': null},
        ],
      ],
    },
  },
};

void main() {
  group('model turnamen', () {
    final l = League.fromRow(grupRow());

    test('poin 3 per set, tanpa seri', () {
      final rows = l.groupStandings('A');
      final byId = {for (final r in rows) r.id: r};
      expect(byId['a']!.pts, 9); // 2 set + 1 set
      expect(byId['a']!.won, 3);
      expect(byId['a']!.lost, 1);
      expect(byId['c']!.pts, 6); // 1 + 1
      expect(byId['d']!.pts, 3);
      expect(byId['b']!.pts, 0);
      expect(rows.first.id, 'a');
      expect(byId['a']!.played, 2);
      expect(byId['b']!.played, 1);
    });

    test('hasil 1-1 bukan menang', () {
      final o = l.matchOutcome(l.matches[1])!;
      expect(o.winner, 'D');
      expect(o.setsA, 1);
      expect(l.matchOutcome(l.matches[3]), isNull);
    });

    test('babak gugur BO3', () {
      final k1 = l.koRounds[0].matches[0];
      final o = l.koOutcome(k1)!;
      expect(o.winner, 'A');
      expect(o.setsA, 2);
      expect(o.setsB, 1);
      // k2 baru 1 set di BO3: belum selesai
      expect(l.koOutcome(l.koRounds[0].matches[1]), isNull);
      expect(l.koRounds.map((r) => r.name), ['Semifinal', 'Final']);
      expect(l.champion, isNull);
      expect(l.refById('k3')!.ready, isFalse);
    });

    test('BO1', () {
      final row = grupRow();
      final d = Map<String, Object?>.from(row['data']! as Map)..['koBestOf'] = 1;
      final x = League.fromRow({...row, 'data': d});
      expect(x.koOutcome(x.koRounds[0].matches[1])!.winner, 'A');
    });

    test('agregat format lama', () {
      final row = grupRow();
      final d = Map<String, Object?>.from(row['data']! as Map);
      d['koBestOf'] = 2;
      d['ko'] = {
        'rounds': [
          [
            {
              'id': 'x',
              'a': 'a',
              'b': 'b',
              'sets': [
                [101, 90],
                [80, 101],
              ],
            },
          ],
        ],
      };
      final legacy = League.fromRow({...row, 'data': d});
      expect(legacy.koOutcome(legacy.koRounds[0].matches[0])!.winner, 'B');
      expect(legacy.champion, 'b');
    });

    test('teks bagikan', () {
      final k = tourShareText(l, const ShareStandings());
      expect(k, contains('KLASEMEN'));
      expect(k, contains('Andi / Budi'));
      expect(k, contains('*9* poin'));
      expect(k, isNot(contains('Seri')));
      final j = tourShareText(l, const ShareDay(1));
      expect(j, contains('PEKAN 1'));
      expect(j, contains('101–80, 101–95'));
      expect(tourShareText(l, const ShareBracket()), contains('Semifinal'));
      final o = tourShareText(l, const ShareStatus(MatchStatus.belum));
      expect(o, contains('BELUM MAIN'));
      expect(o, contains('Coki / Dedi vs Gani / Heri (Grup A)'));
      expect(o, contains('Eko / Fajar vs Coki / Dedi (berjalan: 101–50)'));
      expect(o, isNot(contains('Andi / Budi vs Coki')));
      expect(statusSections(l, MatchStatus.belum).map((x) => x.$1), ['Pekan 2', 'Semifinal']);
      final done = tourShareText(l, const ShareStatus(MatchStatus.selesai));
      expect(done, contains('HASIL PARTAI'));
      expect(done, contains('101–80, 101–95'));
      expect(done, isNot(contains('Gani / Heri vs')));
      expect(statusSections(l, MatchStatus.semua).fold<int>(0, (a, x) => a + x.$2.length), 6); // final belum ada lawan
    });
  });

  group('layar turnamen', () {
    late List<Map<String, Object?>> sent;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      sent = [];
      TourStore.api = TourApi(
        client: MockClient((req) async {
          final path = req.url.path;
          if (path.endsWith('/pcc_league_state')) return http.Response(jsonEncode([grupRow()]), 200);
          if (path.endsWith('/pcc_players')) return http.Response('[]', 200);
          if (path.endsWith('/rpc/pcc_league_set_match')) {
            sent.add((jsonDecode(req.body) as Map).cast<String, Object?>());
            return http.Response('{"updated_at":"2026-12-10T11:00:00Z"}', 200);
          }
          return http.Response('{"message":"tidak dikenal"}', 404);
        }),
      );
    });

    Future<void> pumpScreen(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(theme: buildTheme(DxTheme.pcc), home: const TurnamenScreen()));
      await tester.pumpAndSettle();
    }

    testWidgets('klasemen, jadwal, lalu kirim hasil', (tester) async {
      await TourStore.setSession(const MandateSession(token: 'tok', nama: 'Nana', label: 'Nana (mandat)'));
      await pumpScreen(tester);
      expect(find.text('LIGA ANTAR POS'), findsOneWidget);
      expect(find.text('Klasemen'), findsOneWidget);
      expect(find.text('Andi / Budi'), findsWidgets);
      expect(find.text('9'), findsOneWidget);

      await tester.tap(find.text('Jadwal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Belum main (1)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('PEKAN 1'), findsNothing); // pekan 1 sudah selesai semua
      expect(find.textContaining('PEKAN 2'), findsOneWidget);
      await tester.tap(find.text('Belum main').first);
      await tester.pumpAndSettle();
      expect(find.text('MAIN DI PAPAN SKOR'), findsOneWidget);

      await tester.tap(find.text('ISI HASIL LANGSUNG'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextField);
      expect(fields, findsNWidgets(4));
      await tester.enterText(fields.at(0), '101');
      await tester.enterText(fields.at(1), '88');
      await tester.enterText(fields.at(2), '76');
      await tester.enterText(fields.at(3), '101');
      await tester.tap(find.text('KIRIM KE TURNAMEN'));
      await tester.pumpAndSettle();
      expect(sent, hasLength(1));
      expect(sent.single['p_match'], 'm4');
      expect(sent.single['p_sets'], [
        [101, 88],
        [76, 101],
      ]);
      expect(sent.single['p_token'], 'tok');
    });

    testWidgets('batalkan hasil mengirim skor kosong', (tester) async {
      await TourStore.setSession(const MandateSession(token: 'tok', nama: 'Nana', label: 'Nana (mandat)'));
      await pumpScreen(tester);
      await tester.tap(find.text('Jadwal'));
      await tester.pumpAndSettle();
      expect(find.text('101–80, 101–95'), findsNothing); // filter awal: belum main
      await tester.tap(find.text('Semua'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('101–80, 101–95'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('UBAH / BATALKAN HASIL'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('BATALKAN HASIL'));
      await tester.tap(find.text('BATALKAN HASIL'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ya, batalkan'));
      await tester.pumpAndSettle();
      expect(sent, hasLength(1));
      expect(sent.single['p_match'], 'm1');
      expect(sent.single['p_sets'], isEmpty);
      expect(sent.single['p_wo'], isNull);
    });

    testWidgets('bagan dan gambar bagikan tanpa overflow', (tester) async {
      await pumpScreen(tester);
      await tester.tap(find.text('Bagan'));
      await tester.pumpAndSettle();
      expect(find.text('SEMIFINAL'), findsOneWidget);
      final l = League.fromRow(grupRow());
      for (final item in const [
        ShareStandings(),
        ShareDay(1),
        ShareDay(2),
        ShareBracket(),
        ShareStatus(MatchStatus.belum),
        ShareStatus(MatchStatus.selesai),
        ShareStatus(MatchStatus.semua),
      ]) {
        final card = TourShareCard(league: l, item: item);
        await tester.pumpWidget(
          FittedBox(
            child: Directionality(textDirection: TextDirection.ltr, child: card),
          ),
        );
        await tester.pump();
        final e = tester.takeException();
        if (e != null) debugPrint("ITEM $item ${(e as FlutterError).toStringDeep()}");
        expect(e, isNull);
      }
    });

    testWidgets('tanpa internet: hasil masuk antrean', (tester) async {
      await TourStore.setSession(const MandateSession(token: 'tok', nama: 'Nana', label: 'Nana (mandat)'));
      TourStore.api = TourApi(client: MockClient((req) async => throw Exception('offline')));
      final ok = await TourStore.send(
        PendingResult(
          leagueId: 'T1',
          matchId: 'm4',
          label: 'x',
          sets: const [
            [1, 2],
          ],
          savedAt: DateTime(2026),
        ),
      );
      expect(ok, isFalse);
      expect(TourStore.pendingCount.value, 1);
    });
  });
}
