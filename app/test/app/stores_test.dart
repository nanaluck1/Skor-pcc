import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skor_pcc/app/match_controller.dart';
import 'package:skor_pcc/app/stores.dart';
import 'package:skor_pcc/app/theme.dart';
import 'package:skor_pcc/rules/rules.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  MatchController sample(DateTime at, {int points = 30}) => MatchController(
    Match.start(RuleSet(target: 101)).apply(RoundScored(Team.a, points)),
    const TeamNames(a: 'Budi', b: 'Joko'),
    startedAt: at,
  );

  test('riwayat: simpan, terbaru di atas, tidak dobel, bisa dihapus', () async {
    final m1 = sample(DateTime(2026, 12, 1));
    final m2 = sample(DateTime(2026, 12, 2));
    await HistoryStore.add(m1);
    await HistoryStore.add(m2);
    await HistoryStore.add(sample(DateTime(2026, 12, 1), points: 45)); // sama dengan m1
    var list = await HistoryStore.list();
    expect(list.map((e) => e.id), [m1.id, m2.id]);
    expect(list.first.match.state.teamA.points, 45);
    expect(list.first.match.names.of(Team.b), 'Joko');

    await HistoryStore.delete(m2.id);
    list = await HistoryStore.list();
    expect(list.map((e) => e.id), [m1.id]);
  });

  test('nama pemain: terbaru dulu, tanpa dobel, kosong diabaikan', () async {
    await PlayerStore.remember(['Budi', 'Joko']);
    await PlayerStore.remember([' budi ', '']);
    expect(await PlayerStore.list(), ['budi', 'Joko']);
    await PlayerStore.delete('Joko');
    expect(await PlayerStore.list(), ['budi']);
  });

  test('pengaturan tersimpan', () async {
    AppSettings.keepScreenOn = false;
    AppSettings.haptics = false;
    AppSettings.defaultTarget = 7;
    await AppSettings.save();
    AppSettings.keepScreenOn = true;
    AppSettings.defaultTarget = 101;
    await AppSettings.load();
    expect(AppSettings.keepScreenOn, isFalse);
    expect(AppSettings.haptics, isFalse);
    expect(AppSettings.defaultTarget, 7);
  });

  test('mode tampilan tersimpan; bawaan ikuti HP', () async {
    await AppSettings.load();
    expect(AppSettings.themeMode, 'system');
    expect(themeModeNotifier.value, ThemeMode.system);
    AppSettings.themeMode = 'dark';
    await AppSettings.save();
    AppSettings.themeMode = 'light';
    await AppSettings.load();
    expect(AppSettings.themeMode, 'dark');
    expect(themeModeNotifier.value, ThemeMode.dark);
    AppSettings.themeMode = 'system';
    AppSettings.applyTheme();
  });

  test('warna pasangan tersimpan dan dipasang ke tema terang dan gelap', () async {
    AppSettings.paletteId = TeamPalette.emasPerak.id;
    await AppSettings.save();
    AppSettings.paletteId = TeamPalette.merahBiru.id;
    await AppSettings.load();
    expect(AppSettings.paletteId, 'emas-perak');
    expect(themeNotifier.value.cardScoreA, TeamPalette.emasPerak.a.deep);
    expect(darkThemeNotifier.value.cardScoreA, TeamPalette.emasPerak.a.bright);
    expect(paletteNotifier.value.b.name, 'perak');
    expect(DxTheme.pcc.withTeams(TeamPalette.merahBiru), same(DxTheme.pcc));
    expect(TeamPalette.byId('tidak-ada'), TeamPalette.merahBiru);
    AppSettings.paletteId = TeamPalette.merahBiru.id;
    AppSettings.applyTheme();
  });
}
