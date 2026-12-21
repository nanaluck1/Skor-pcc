import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skor_pcc/app/match_controller.dart';
import 'package:skor_pcc/app/stores.dart';
import 'package:skor_pcc/app/theme.dart';
import 'package:skor_pcc/features/scoreboard/turn_timer.dart';
import 'package:skor_pcc/features/share/share_image.dart';
import 'package:skor_pcc/main.dart';
import 'package:skor_pcc/rules/rules.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> tapText(WidgetTester t, String text) async {
    await t.ensureVisible(find.text(text).last);
    await t.tap(find.text(text).last);
    await t.pumpAndSettle();
  }

  testWidgets('beranda menampilkan nama aplikasi', (tester) async {
    await tester.pumpWidget(const SkorPccApp());
    await tester.pumpAndSettle();
    expect(find.text('SKOR PCC'), findsOneWidget);
    expect(find.text('Pos Ceper Community • Sejak 2021'), findsOneWidget);
    for (final m in ['ORADO', 'PORDI', 'FKD', 'MANUAL']) {
      expect(find.text(m), findsOneWidget);
    }
  });

  testWidgets('mulai ORADO, input poin, pelanggaran resmi, undo, lalu tersimpan', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const SkorPccApp());
    await tester.pumpAndSettle();
    await tapText(tester, 'ORADO');
    await tester.enterText(find.byType(TextField).at(0), 'Budi');
    await tapText(tester, 'MULAI PERTANDINGAN');
    expect(find.bySemanticsLabel('Balak 0'), findsOneWidget);

    // Pasangan A menang putaran 1 dengan 30 poin.
    await tester.tap(find.text('Budi'));
    await tester.pumpAndSettle();
    // Ketuk nama membuka dialog nama; tutup, lalu ketuk angka skor.
    await tapText(tester, 'Batal');
    await tester.tap(find.text('0').first);
    await tester.pumpAndSettle();
    await tapText(tester, '3');
    await tapText(tester, '0');
    await tapText(tester, 'Simpan poin');
    expect(find.text('30'), findsOneWidget);
    expect(find.bySemanticsLabel('Balak 1'), findsOneWidget);

    // Pelanggaran: Pasangan A lewat waktu → B +11.
    await tester.tap(find.text('0').first);
    await tester.pumpAndSettle();
    await tapText(tester, 'Pelanggaran');
    await tapText(tester, 'Budi');
    // Daftar resmi ORADO: denda terisi otomatis (+11).
    await tapText(tester, 'Jenis pelanggaran');
    await tapText(tester, 'Melewati batas waktu 30 detik');
    await tapText(tester, 'Catat pelanggaran');
    expect(find.text('11'), findsOneWidget);

    await tapText(tester, 'Undo');
    expect(find.text('11'), findsNothing);

    final saved = await MatchController.loadSaved();
    expect(saved!.state.teamA.points, 30);
    expect(saved.names.of(Team.a), 'Budi');
  });

  testWidgets('menang set menampilkan dialog lalu set baru', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final c = MatchController(
      Match.replay(RuleSet.pordi(), const [RoundScored(Team.b, 6)]),
      const TeamNames(a: 'Merah', b: 'Biru'),
    );
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (_) => const SizedBox())));
    await c.save();
    await tester.pumpWidget(const SkorPccApp());
    await tester.pumpAndSettle();
    await tapText(tester, 'LANJUTKAN PERTANDINGAN');
    expect(find.bySemanticsLabel('Gocokan 2'), findsOneWidget);
    await tester.tap(find.text('6'));
    await tester.pumpAndSettle();
    await tapText(tester, '1');
    await tapText(tester, 'Simpan poin');
    expect(find.text('Biru menang set!'), findsOneWidget);
    await tapText(tester, 'Lanjut set berikutnya');
    expect(find.bySemanticsLabel('Gocokan 1'), findsOneWidget);
    expect(find.textContaining('Set 2'), findsWidgets);
  });

  testWidgets('target ketik sendiri: pelanggaran tulis sendiri dengan keterangan', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SkorPccApp());
    await tester.pumpAndSettle();
    await tapText(tester, 'MANUAL');
    await tester.enterText(find.byType(TextField).first, '51');
    await tapText(tester, 'Gocokan saja');
    await tapText(tester, 'MULAI PERTANDINGAN');
    expect(find.bySemanticsLabel('Gocokan 1'), findsOneWidget);

    await tester.tap(find.text('0').first);
    await tester.pumpAndSettle();
    await tapText(tester, 'Pelanggaran');
    // Tanpa jenis ditolak; "Lainnya" wajib keterangan.
    await tapText(tester, '5');
    await tapText(tester, 'Catat pelanggaran');
    expect(find.text('Pilih jenis pelanggaran dulu.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tapText(tester, 'Jenis pelanggaran');
    await tapText(tester, 'Lainnya');
    await tapText(tester, 'Catat pelanggaran');
    expect(find.text('Tulis keterangan pelanggarannya.'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, 'Keterangan pelanggaran (wajib)'), 'Main HP');
    await tapText(tester, 'Catat pelanggaran');
    expect(find.text('5'), findsOneWidget);
    expect(find.text('Pelanggaran · +5'), findsOneWidget);
    expect(await MatchController.recentNotes(), ['Main HP']);
  });

  testWidgets('selesai menyimpan ke riwayat, nama tersimpan, lalu bisa dihapus', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    final c = MatchController(
      Match.replay(RuleSet(target: 7), const [RoundScored(Team.a, 7), NextSetStarted(), RoundScored(Team.b, 3)]),
      const TeamNames(a: 'Merah', b: 'Biru'),
    );
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (_) => const SizedBox())));
    await c.save();
    await tester.pumpWidget(const SkorPccApp());
    await tester.pumpAndSettle();
    await tapText(tester, 'LANJUTKAN PERTANDINGAN');
    await tapText(tester, 'Selesai');
    await tapText(tester, 'Selesai & simpan');
    expect(find.text('LANJUTKAN PERTANDINGAN'), findsNothing);
    expect(await MatchController.loadSaved(), isNull);

    await tapText(tester, 'Lihat semua');
    expect(find.text('Merah  vs  Biru'), findsOneWidget);
    await tapText(tester, 'Merah  vs  Biru');
    expect(find.textContaining('Set 1: 7 - 0'), findsOneWidget);
    expect(find.textContaining('belum selesai'), findsOneWidget);
    await tester.tap(find.byTooltip('Hapus'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Hapus');
    expect(find.textContaining('Belum ada pertandingan'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tapText(tester, 'PORDI');
    await tapText(tester, 'Merah');
    expect(find.widgetWithText(TextField, 'Merah'), findsOneWidget);
  });

  testWidgets('tampilan Terang / Gelap / Ikuti HP di Pengaturan', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    addTearDown(() => themeModeNotifier.value = ThemeMode.system);
    await tester.pumpWidget(const SkorPccApp());
    await tester.pumpAndSettle();
    await tapText(tester, 'Pengaturan');
    expect(find.text('Ikuti HP'), findsOneWidget);
    await tapText(tester, 'Gelap');
    var ctx = tester.element(find.text('Pengaturan').first);
    expect(Theme.of(ctx).scaffoldBackgroundColor, DxTheme.pccGelap.bg);
    expect((await SharedPreferences.getInstance()).getString('pcc_set_theme_mode'), 'dark');
    await tapText(tester, 'Terang');
    ctx = tester.element(find.text('Pengaturan').first);
    expect(Theme.of(ctx).scaffoldBackgroundColor, DxTheme.pcc.bg);
  });

  testWidgets('mode FKD (Balak 0–6) dari beranda', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SkorPccApp());
    await tester.pumpAndSettle();
    await tapText(tester, 'FKD');
    expect(find.text('Gocokan saja'), findsNothing);
    await tapText(tester, 'MULAI PERTANDINGAN');
    expect(find.text('Putaran 1 dari 7'), findsOneWidget);
    expect(find.text('Seri'), findsNWidgets(2));
    await tester.tap(find.text('0').first);
    await tester.pumpAndSettle();
    await tapText(tester, '9');
    await tapText(tester, 'Simpan poin');
    expect(find.text('Unggul 9'), findsOneWidget);
    expect(find.text('Tertinggal 9'), findsOneWidget);
    expect(find.text('Putaran 2 dari 7'), findsOneWidget);
    final saved = await MatchController.loadSaved();
    expect(saved!.rules.byBalak, isTrue);
  });

  testWidgets('gambar share memuat nama, mode, dan rincian set', (tester) async {
    final m = Match.replay(RuleSet.pordi(), const [RoundScored(Team.a, 7), NextSetStarted(), RoundScored(Team.b, 3)]);
    tester.view.physicalSize = const Size(1080, 1350);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ShareCard(
          state: m.state,
          rules: m.rules,
          names: const TeamNames(a: 'Merah', b: 'Biru'),
          date: DateTime(2026, 12, 9),
        ),
      ),
    );
    expect(find.text('PORDI 7'), findsOneWidget);
    expect(find.text('Rabu, 9 Desember 2026'), findsOneWidget);
    expect(find.text('UNGGUL'), findsOneWidget);
    expect(find.text('Set 1'), findsOneWidget);
    expect(find.text('Set 2'), findsOneWidget);
    expect(find.text('berjalan'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('bagikan menawarkan pilihan gambar atau teks', (tester) async {
    final m = Match.replay(RuleSet.orado(), const [RoundScored(Team.a, 20)]);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => shareMatch(ctx, state: m.state, rules: m.rules, names: const TeamNames()),
            child: const Text('Bagikan'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Bagikan'));
    await tester.pumpAndSettle();
    expect(find.text('Gambar'), findsOneWidget);
    expect(find.text('Teks'), findsOneWidget);
  });

  testWidgets('countdown 30 detik ORADO: aktifkan, reset wasit, habis, matikan', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    var clock = DateTime(2026, 12, 21, 20);
    TurnTimerState.now = () => clock;
    addTearDown(() => TurnTimerState.now = DateTime.now);

    await tester.pumpWidget(const SkorPccApp());
    await tester.pumpAndSettle();
    await tapText(tester, 'ORADO');
    await tapText(tester, 'MULAI PERTANDINGAN');
    expect(find.byType(TurnTimer), findsNothing);

    // Aktifkan dari menu papan skor.
    await tester.tap(find.byTooltip('Menu lain'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckedPopupMenuItem<String>));
    await tester.pumpAndSettle();
    expect(find.byType(TurnTimer), findsOneWidget);
    expect(find.text('TEKAN RESET UNTUK MULAI'), findsOneWidget);

    // Wasit menekan Reset: waktu berjalan.
    await tester.tap(find.byKey(const Key('turnTimerReset')));
    await tester.pump();
    clock = clock.add(const Duration(seconds: 12));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('18'), findsOneWidget);
    expect(find.text('WAKTU LANGKAH'), findsOneWidget);

    // Lewat 30 detik: waktu habis.
    clock = clock.add(const Duration(seconds: 20));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('WAKTU HABIS'), findsOneWidget);

    // Reset lagi: kembali 30.
    await tester.tap(find.byKey(const Key('turnTimerReset')));
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('WAKTU LANGKAH'), findsOneWidget);
    expect(find.descendant(of: find.byType(TurnTimer), matching: find.text('30')), findsOneWidget);

    // Matikan lagi; pengaturan tersimpan.
    await tester.tap(find.byTooltip('Menu lain'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckedPopupMenuItem<String>));
    await tester.pumpAndSettle();
    expect(find.byType(TurnTimer), findsNothing);
    expect(AppSettings.turnTimer, isFalse);
  });
}
