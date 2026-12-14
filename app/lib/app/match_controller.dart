import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../rules/rules.dart';

/// Pertandingan yang sedang berjalan + nama pasangan. Setiap perubahan langsung
/// disimpan di HP, jadi aplikasi bisa ditutup kapan saja.
class MatchController extends ChangeNotifier {
  MatchController(this._match, this._names, {DateTime? startedAt}) : startedAt = startedAt ?? DateTime.now();

  static const _storageKey = 'pcc_current_match_v1';

  Match _match;
  TeamNames _names;
  final DateTime startedAt;

  /// Penanda pertandingan untuk riwayat.
  String get id => startedAt.toIso8601String();

  Match get match => _match;
  RuleSet get rules => _match.rules;
  MatchState get state => _match.state;
  TeamNames get names => _names;
  bool get canUndo => _match.canUndo;

  /// Terapkan aksi. Mengembalikan pesan kesalahan bila ditolak.
  String? apply(MatchEvent event) {
    try {
      _match = _match.apply(event);
    } on RuleError catch (e) {
      return e.message;
    }
    _changed();
    return null;
  }

  String? undo() {
    if (!_match.canUndo) return 'Tidak ada langkah untuk dibatalkan.';
    _match = _match.undo();
    _changed();
    return null;
  }

  void rename(String a, String b) {
    _names = TeamNames(a: a.trim(), b: b.trim());
    _changed();
  }

  /// Tukar posisi meja: nama dan seluruh skor ikut bertukar.
  void swapSides() {
    final swapped = _match.events.map(_swapEvent).toList();
    _match = Match.replay(_match.rules, swapped);
    _names = TeamNames(a: _names.b, b: _names.a);
    _changed();
  }

  static MatchEvent _swapEvent(MatchEvent e) => switch (e) {
    RoundScored() => RoundScored(e.team.other, e.points),
    ViolationCommitted() => ViolationCommitted(
      code: e.code,
      offender: e.offender.other,
      points: e.points,
      subType: e.subType,
      note: e.note,
    ),
    _ => e,
  };

  void _changed() {
    notifyListeners();
    save();
  }

  Map<String, Object?> toJson() => {
    'rules': rules.toJson(),
    'names': {'a': _names.a, 'b': _names.b},
    'events': [for (final e in _match.events) e.toJson()],
    'startedAt': startedAt.toIso8601String(),
  };

  static MatchController fromJson(Map<String, Object?> j) {
    final rules = RuleSet.fromJson((j['rules']! as Map).cast<String, Object?>());
    final events = [for (final e in j['events']! as List) MatchEvent.fromJson((e as Map).cast<String, Object?>())];
    final n = (j['names'] as Map?) ?? const {};
    return MatchController(
      Match.replay(rules, events),
      TeamNames(a: (n['a'] as String?) ?? '', b: (n['b'] as String?) ?? ''),
      startedAt: DateTime.tryParse((j['startedAt'] as String?) ?? ''),
    );
  }

  Future<void> save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(toJson()));
  }

  /// Pertandingan terakhir yang tersimpan, atau null.
  static Future<MatchController?> loadSaved() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null) return null;
    try {
      return fromJson((jsonDecode(raw) as Map).cast<String, Object?>());
    } catch (_) {
      return null; // data rusak: mulai baru saja
    }
  }

  static const _notesKey = 'pcc_recent_notes_v1';

  /// Keterangan pelanggaran yang pernah diketik, terbaru dulu.
  static Future<List<String>> recentNotes() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_notesKey) ?? const [];
  }

  static Future<void> rememberNote(String note) async {
    final n = note.trim();
    if (n.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final list = [n, ...?prefs.getStringList(_notesKey)?.where((x) => x.toLowerCase() != n.toLowerCase())];
    await prefs.setStringList(_notesKey, list.take(12).toList());
  }

  static Future<void> clearSaved() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }
}
