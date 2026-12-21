import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

import 'match_controller.dart';
import 'theme.dart';

/// Pertandingan yang sudah disimpan ke riwayat.
class HistoryEntry {
  HistoryEntry({required this.id, required this.savedAt, required this.match});

  final String id;
  final DateTime savedAt;
  final MatchController match;
}

/// Riwayat pertandingan, terbaru di atas. Disimpan di HP.
abstract final class HistoryStore {
  static const _key = 'pcc_history_v1';
  static const maxEntries = 300;

  static Future<List<HistoryEntry>> list() async {
    final prefs = await SharedPreferences.getInstance();
    final out = <HistoryEntry>[];
    for (final raw in prefs.getStringList(_key) ?? const <String>[]) {
      try {
        final j = (jsonDecode(raw) as Map).cast<String, Object?>();
        out.add(
          HistoryEntry(
            id: j['id']! as String,
            savedAt: DateTime.parse(j['savedAt']! as String),
            match: MatchController.fromJson((j['match']! as Map).cast<String, Object?>()),
          ),
        );
      } catch (_) {
        // lewati data rusak
      }
    }
    return out;
  }

  /// Simpan pertandingan. Pertandingan yang sama (dilihat dari waktu mulai)
  /// tidak dicatat dua kali.
  static Future<void> add(MatchController m) async {
    final prefs = await SharedPreferences.getInstance();
    final id = m.id;
    final entry = jsonEncode({'id': id, 'savedAt': DateTime.now().toIso8601String(), 'match': m.toJson()});
    final rest = (prefs.getStringList(_key) ?? const <String>[]).where((r) => !_hasId(r, id));
    await prefs.setStringList(_key, [entry, ...rest].take(maxEntries).toList());
  }

  static Future<void> delete(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_key) ?? const <String>[];
    await prefs.setStringList(_key, list.where((r) => !_hasId(r, id)).toList());
  }

  static bool _hasId(String raw, String id) {
    try {
      return (jsonDecode(raw) as Map)['id'] == id;
    } catch (_) {
      return false;
    }
  }
}

/// Nama pemain atau pasangan yang pernah dipakai, terbaru dulu.
abstract final class PlayerStore {
  static const _key = 'pcc_players_v1';
  static const maxNames = 40;

  static Future<List<String>> list() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_key) ?? const [];
  }

  static Future<void> remember(Iterable<String> names) async {
    final clean = [
      for (final n in names)
        if (n.trim().isNotEmpty) n.trim(),
    ];
    if (clean.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final lower = clean.map((n) => n.toLowerCase()).toSet();
    final old = (prefs.getStringList(_key) ?? const <String>[]).where((n) => !lower.contains(n.toLowerCase()));
    await prefs.setStringList(_key, [...clean, ...old].take(maxNames).toList());
  }

  static Future<void> delete(String name) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_key) ?? const <String>[];
    await prefs.setStringList(_key, list.where((n) => n != name).toList());
  }
}

/// Pengaturan aplikasi. Dibaca sekali saat aplikasi dibuka.
abstract final class AppSettings {
  static const _screenKey = 'pcc_set_screen_on';
  static const _hapticKey = 'pcc_set_haptic';
  static const _targetKey = 'pcc_set_default_target';
  static const _modeKey = 'pcc_set_theme_mode';
  static const _paletteKey = 'pcc_set_team_colors';
  static const _turnTimerKey = 'pcc_set_turn_timer';

  static bool keepScreenOn = true;
  static bool haptics = true;
  static int defaultTarget = 101;

  /// Hitung mundur waktu per langkah di papan skor ORADO (bawaan mati).
  static bool turnTimer = false;
  static const turnTimerSeconds = 30;

  /// Nilai [defaultTarget] untuk mode Balak 0–6.
  static const balakCycleTarget = 0;

  /// 'system' (ikuti HP, bawaan), 'light', atau 'dark'.
  static String themeMode = 'system';
  static String paletteId = TeamPalette.merahBiru.id;

  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    keepScreenOn = prefs.getBool(_screenKey) ?? true;
    haptics = prefs.getBool(_hapticKey) ?? true;
    defaultTarget = prefs.getInt(_targetKey) ?? 101;
    turnTimer = prefs.getBool(_turnTimerKey) ?? false;
    final m = prefs.getString(_modeKey);
    themeMode = m == 'light' || m == 'dark' ? m! : 'system';
    paletteId = prefs.getString(_paletteKey) ?? TeamPalette.merahBiru.id;
    applyTheme();
  }

  static Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_screenKey, keepScreenOn);
    await prefs.setBool(_hapticKey, haptics);
    await prefs.setInt(_targetKey, defaultTarget);
    await prefs.setBool(_turnTimerKey, turnTimer);
    await prefs.setString(_modeKey, themeMode);
    await prefs.setString(_paletteKey, paletteId);
  }

  /// Pasang tema dan warna pasangan yang dipilih.
  static void applyTheme() {
    final p = TeamPalette.byId(paletteId);
    paletteNotifier.value = p;
    themeNotifier.value = DxTheme.pcc.withTeams(p);
    darkThemeNotifier.value = DxTheme.pccGelap.withTeams(p);
    themeModeNotifier.value = switch (themeMode) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  /// Getar ringan bila diaktifkan.
  static void tap() {
    if (haptics) HapticFeedback.selectionClick();
  }

  static void bump() {
    if (haptics) HapticFeedback.lightImpact();
  }
}

/// Hasil memulihkan cadangan.
class RestoreResult {
  const RestoreResult({required this.matchesAdded, required this.matchesInFile, required this.playersAdded});
  final int matchesAdded;
  final int matchesInFile;
  final int playersAdded;
}

/// Cadangan data ke satu file JSON: riwayat, nama pemain, dan catatan.
/// Memulihkan cadangan menggabungkan data, tidak menghapus yang sudah ada.
abstract final class Backup {
  static const app = 'skor-pcc';
  static const version = 1;
  static const _notesKey = 'pcc_recent_notes_v1';

  /// Nama file, misalnya skor-pcc-cadangan-2026-12-08.json
  static String fileName(DateTime now) {
    String two(int n) => n.toString().padLeft(2, '0');
    return 'skor-pcc-cadangan-${now.year}-${two(now.month)}-${two(now.day)}.json';
  }

  static Future<String> export() async {
    final prefs = await SharedPreferences.getInstance();
    final history = <Object?>[];
    for (final raw in prefs.getStringList(HistoryStore._key) ?? const <String>[]) {
      try {
        history.add(jsonDecode(raw));
      } catch (_) {}
    }
    return const JsonEncoder.withIndent(' ').convert({
      'app': app,
      'version': version,
      'createdAt': DateTime.now().toIso8601String(),
      'history': history,
      'players': prefs.getStringList(PlayerStore._key) ?? const <String>[],
      'notes': prefs.getStringList(_notesKey) ?? const <String>[],
    });
  }

  /// Gabungkan isi cadangan. Lempar [FormatException] bila file bukan
  /// cadangan Skor PCC.
  static Future<RestoreResult> restore(String text) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      throw const FormatException('File ini bukan cadangan Skor PCC.');
    }
    if (decoded is! Map || decoded['app'] != app || decoded['history'] is! List) {
      throw const FormatException('File ini bukan cadangan Skor PCC.');
    }
    final prefs = await SharedPreferences.getInstance();

    // Riwayat: tambahkan yang belum ada (dilihat dari id), urut terbaru dulu.
    final existing = prefs.getStringList(HistoryStore._key) ?? const <String>[];
    final byId = <String, (DateTime, String)>{};
    void put(Map j, String raw) {
      final id = j['id'], saved = DateTime.tryParse('${j['savedAt']}');
      if (id is! String || saved == null || j['match'] is! Map) return;
      byId.putIfAbsent(id, () => (saved, raw));
    }

    for (final raw in existing) {
      try {
        put(jsonDecode(raw) as Map, raw);
      } catch (_) {}
    }
    final before = byId.length;
    var inFile = 0;
    for (final j in decoded['history'] as List) {
      if (j is! Map) continue;
      try {
        MatchController.fromJson((j['match'] as Map).cast<String, Object?>());
      } catch (_) {
        continue;
      }
      inFile++;
      put(j, jsonEncode(j));
    }
    final added = byId.length - before;
    final merged = byId.values.toList()..sort((a, b) => b.$1.compareTo(a.$1));
    await prefs.setStringList(HistoryStore._key, merged.take(HistoryStore.maxEntries).map((e) => e.$2).toList());

    // Nama pemain dan catatan: gabungkan tanpa dobel.
    List<String> strings(Object? v) => v is List ? v.whereType<String>().toList() : const [];
    final oldPlayers = prefs.getStringList(PlayerStore._key) ?? const <String>[];
    final lower = oldPlayers.map((n) => n.toLowerCase()).toSet();
    final newPlayers = [
      for (final n in strings(decoded['players']))
        if (lower.add(n.toLowerCase())) n,
    ];
    await prefs.setStringList(PlayerStore._key, [...oldPlayers, ...newPlayers].take(PlayerStore.maxNames).toList());
    final oldNotes = prefs.getStringList(_notesKey) ?? const <String>[];
    final noteSet = oldNotes.map((n) => n.toLowerCase()).toSet();
    await prefs.setStringList(
      _notesKey,
      [
        ...oldNotes,
        for (final n in strings(decoded['notes']))
          if (noteSet.add(n.toLowerCase())) n,
      ].take(12).toList(),
    );

    return RestoreResult(matchesAdded: added, matchesInFile: inFile, playersAdded: newPlayers.length);
  }
}
