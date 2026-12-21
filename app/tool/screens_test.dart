// ignore_for_file: invalid_use_of_visible_for_testing_member
// Tangkapan layar untuk pemeriksaan tampilan (bukan bagian uji CI).
// Jalankan: flutter test tool/screens_test.dart --update-goldens
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skor_pcc/app/match_controller.dart';
import 'package:skor_pcc/app/stores.dart';
import 'package:skor_pcc/app/theme.dart';
import 'package:skor_pcc/features/new_match/new_match_screen.dart';
import 'package:skor_pcc/features/scoreboard/scoreboard_screen.dart';
import 'package:skor_pcc/features/scoreboard/turn_timer.dart';
import 'package:skor_pcc/features/share/share_image.dart';
import 'package:skor_pcc/main.dart';
import 'package:skor_pcc/rules/rules.dart';

Future<void> _font(String family, List<String> files) async {
  final l = FontLoader(family);
  for (final f in files) {
    l.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
  }
  await l.load();
}

void main() {
  setUpAll(() async {
    await _font('BarlowCondensed', ['600', '700', '800'].map((w) => 'assets/fonts/BarlowCondensed-$w.ttf').toList());
    await _font(
      'PlusJakartaSans',
      ['400', '500', '600', '700', '800'].map((w) => 'assets/fonts/PlusJakartaSans-$w.ttf').toList(),
    );
    final root = Platform.environment['FLUTTER_ROOT'] ?? '/home/user/sdk/flutter';
    await _font('MaterialIcons', ['$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
  });

  Match sample() => Match.replay(RuleSet.orado(), const [
    RoundScored(Team.a, 22),
    RoundScored(Team.b, 18),
    ViolationCommitted(code: 'WRONG', offender: Team.b),
    RoundScored(Team.a, 17),
    RoundScored(Team.b, 23),
  ]);

  Future<void> shot(
    WidgetTester t,
    Widget home,
    String name, {
    Size size = const Size(390, 844),
    Future<void> Function()? then,
    bool dark = false,
  }) async {
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(dark ? DxTheme.pccGelap : DxTheme.pcc),
        home: home,
      ),
    );
    await t.pumpAndSettle();
    await t.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await t.pumpAndSettle();
    if (then != null) await then();
    await t.runAsync(() async {
      final el = find.byType(MaterialApp).evaluate().first;
      final img = await captureImage(el);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      File('build/screens/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('beranda', (t) async {
    final c = MatchController(sample(), const TeamNames(a: 'Hendra / Udin', b: 'Asep / Jajang'));
    await t.runAsync(() => c.save());
    await shot(t, const HomeScreen(), 'beranda');
  });
  testWidgets('beranda-gelap', (t) async {
    final c = MatchController(sample(), const TeamNames(a: 'Hendra / Udin', b: 'Asep / Jajang'));
    await t.runAsync(() => c.save());
    await shot(t, const HomeScreen(), 'beranda-gelap', dark: true);
  });
  testWidgets('papan-gelap', (t) async {
    final c = MatchController(sample(), const TeamNames(a: 'Hendra / Udin', b: 'Asep / Jajang'));
    await shot(t, ScoreboardScreen(controller: c), 'papan-gelap', dark: true);
  });
  testWidgets('mulai', (t) async => shot(t, const NewMatchScreen(mode: GameMode.orado), 'mulai'));
  testWidgets('papan', (t) async {
    final c = MatchController(sample(), const TeamNames(a: 'Hendra / Udin', b: 'Asep / Jajang'));
    await shot(t, ScoreboardScreen(controller: c), 'papan');
  });
  testWidgets('papan-pordi', (t) async {
    final c = MatchController(
      Match.replay(RuleSet.pordi(), const [RoundScored(Team.a, 3)]),
      const TeamNames(a: 'Hendra / Udin', b: 'Asep / Jajang'),
    );
    await shot(t, ScoreboardScreen(controller: c), 'papan-pordi');
  });
  testWidgets('layar', (t) async {
    final c = MatchController(sample(), const TeamNames(a: 'Hendra / Udin', b: 'Asep / Jajang'));
    await shot(t, ScoreboardScreen(controller: c), 'layar', size: const Size(844, 390));
  });
  group('countdown', () {
    var clock = DateTime(2026, 12, 21, 20);
    setUp(() {
      AppSettings.turnTimer = true;
      TurnTimerState.now = () => clock;
    });
    tearDown(() {
      AppSettings.turnTimer = false;
      TurnTimerState.now = DateTime.now;
    });
    Future<void> run(WidgetTester t, int seconds) async {
      await t.tap(find.byKey(const Key('turnTimerReset')));
      clock = clock.add(Duration(seconds: seconds));
      await t.pump(const Duration(milliseconds: 250));
      await t.pump(const Duration(milliseconds: 400));
    }

    for (final (name, size, secs) in [
      ('papan-countdown', const Size(390, 844), 8),
      ('papan-countdown-habis', const Size(390, 844), 31),
      ('layar-countdown', const Size(844, 390), 23),
      ('layar-countdown-habis', const Size(844, 390), 40),
      ('layar-kecil-countdown', const Size(740, 360), 3),
    ]) {
      testWidgets(name, (t) async {
        final c = MatchController(sample(), const TeamNames(a: 'Hendra / Udin', b: 'Asep / Jajang'));
        await shot(
          t,
          ScoreboardScreen(controller: c),
          name,
          size: size,
          then: () => run(t, secs),
        );
        clock = clock.add(const Duration(minutes: 1));
        await t.pump(const Duration(seconds: 2));
      });
    }
  });
  testWidgets('pelanggaran', (t) async {
    final c = MatchController(sample(), const TeamNames(a: 'Hendra / Udin', b: 'Asep / Jajang'));
    await shot(
      t,
      ScoreboardScreen(controller: c),
      'pelanggaran',
      then: () async {
        await t.tap(find.text('Pelanggaran').first);
        await t.pumpAndSettle();
        await t.tap(find.text('Jenis pelanggaran'));
        await t.pumpAndSettle();
        await t.tap(find.text('Pelanggaran Ringan').last);
        await t.pumpAndSettle();
      },
    );
  });

  testWidgets('gambar share (render di luar layar)', (t) async {
    final m = Match.replay(RuleSet.orado(), const [
      RoundScored(Team.a, 101),
      NextSetStarted(),
      RoundScored(Team.b, 60),
      ViolationCommitted(code: 'WRONG', offender: Team.a),
      RoundScored(Team.b, 16),
      NextSetStarted(),
      RoundScored(Team.a, 40),
      RoundScored(Team.b, 23),
    ]);
    await t.pumpWidget(const SizedBox());
    await t.runAsync(() async {
      final data = File('assets/brand/icon-app.png').readAsBytesSync();
      final codec = await ui.instantiateImageCodec(data, targetWidth: 160);
      final logo = (await codec.getNextFrame()).image;
      final png = await renderWidgetToPng(
        ShareCard(
          state: m.state,
          rules: m.rules,
          names: const TeamNames(a: 'Hendra / Udin', b: 'Asep / Jajang'),
          date: DateTime(2026, 12, 9),
          logo: logo,
        ),
        view: t.view,
        size: shareCardSize,
      );
      File('build/screens/share.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(png);
    });
  });
}
