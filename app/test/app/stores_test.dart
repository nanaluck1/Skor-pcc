import 'package:flutter_test/flutter_test.dart';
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

  test('tema tersimpan dan langsung dipakai', () async {
    AppSettings.themeId = DxTheme.malam.id;
    await AppSettings.save();
    AppSettings.themeId = DxTheme.klasik.id;
    themeNotifier.value = DxTheme.klasik;
    await AppSettings.load();
    expect(AppSettings.themeId, 'malam');
    expect(themeNotifier.value, same(DxTheme.malam));
    expect(DxTheme.byId('tidak-ada'), same(DxTheme.pcc));
    themeNotifier.value = DxTheme.klasik;
  });

  test('warna pasangan tersimpan dan dipasang ke tema', () async {
    AppSettings.themeId = DxTheme.duel.id;
    AppSettings.paletteId = TeamPalette.emasPerak.id;
    await AppSettings.save();
    AppSettings.paletteId = TeamPalette.merahBiru.id;
    await AppSettings.load();
    expect(AppSettings.paletteId, 'emas-perak');
    expect(themeNotifier.value.cardA, TeamPalette.emasPerak.a.strong);
    expect(paletteNotifier.value.b.name, 'perak');
    expect(DxTheme.klasik.withTeams(TeamPalette.merahBiru), same(DxTheme.klasik));
    expect(TeamPalette.byId('tidak-ada'), TeamPalette.merahBiru);
  });
}
