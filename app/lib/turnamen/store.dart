import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'league.dart';

/// Hasil partai yang belum terkirim (dikirim ulang saat online).
class PendingResult {
  const PendingResult({
    required this.leagueId,
    required this.matchId,
    required this.label,
    required this.sets,
    this.wo,
    required this.savedAt,
  });
  final String leagueId;
  final String matchId;
  final String label;
  final List<List<int>?> sets;
  final String? wo;
  final DateTime savedAt;

  Map<String, Object?> toJson() => {
    'leagueId': leagueId,
    'matchId': matchId,
    'label': label,
    'sets': sets,
    'wo': wo,
    'savedAt': savedAt.toIso8601String(),
  };

  static PendingResult? fromJson(Object? j) {
    if (j is! Map || j['leagueId'] == null || j['matchId'] == null) return null;
    return PendingResult(
      leagueId: '${j['leagueId']}',
      matchId: '${j['matchId']}',
      label: '${j['label'] ?? ''}',
      sets: [
        for (final s in (j['sets'] as List?) ?? const [])
          s is List && s.length >= 2 ? [(s[0] as num).toInt(), (s[1] as num).toInt()] : null,
      ],
      wo: j['wo'] == 'A' || j['wo'] == 'B' ? '${j['wo']}' : null,
      savedAt: DateTime.tryParse('${j['savedAt']}') ?? DateTime.now(),
    );
  }
}

/// Partai turnamen yang dimainkan di papan skor (penanda di pertandingan).
class TourLink {
  const TourLink({
    required this.leagueId,
    required this.matchId,
    required this.label,
    required this.nameA,
    required this.nameB,
  });
  final String leagueId, matchId, label, nameA, nameB;

  Map<String, Object?> toJson() => {'leagueId': leagueId, 'matchId': matchId, 'label': label, 'a': nameA, 'b': nameB};

  static TourLink? fromJson(Object? j) {
    if (j is! Map || j['leagueId'] == null || j['matchId'] == null) return null;
    return TourLink(
      leagueId: '${j['leagueId']}',
      matchId: '${j['matchId']}',
      label: '${j['label'] ?? ''}',
      nameA: '${j['a'] ?? ''}',
      nameB: '${j['b'] ?? ''}',
    );
  }
}

/// Data turnamen di HP: salinan terakhir dari server (bisa dibuka tanpa
/// internet), sesi PIN mandat, antrean hasil, dan Daftar Pemain bersama.
abstract final class TourStore {
  static const _leaguesKey = 'pcc_tour_leagues_v1';
  static const _fetchedKey = 'pcc_tour_fetched_v1';
  static const _playersKey = 'pcc_shared_players_v1';
  static const _sessionKey = 'pcc_tour_mandate_v1';
  static const _pendingKey = 'pcc_tour_pending_v1';
  static const _linksKey = 'pcc_tour_links_v1';

  static TourApi api = TourApi();

  /// Sesi PIN mandat aktif (null = belum masuk).
  static final session = ValueNotifier<MandateSession?>(null);

  /// Jumlah hasil yang menunggu dikirim.
  static final pendingCount = ValueNotifier<int>(0);

  static Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    session.value = MandateSession.fromJson(_decode(p.getString(_sessionKey)));
    final exp = session.value?.expiresAt;
    if (exp != null && exp.isBefore(DateTime.now())) await setSession(null);
    pendingCount.value = (await pending()).length;
  }

  static Object? _decode(String? s) {
    if (s == null) return null;
    try {
      return jsonDecode(s);
    } on FormatException {
      return null;
    }
  }

  // ---------------------------------------------------------------- turnamen

  static List<League> _parse(Object? raw) {
    final out = <League>[];
    for (final r in (raw as List?) ?? const []) {
      if (r is! Map) continue;
      try {
        final l = League.fromRow(r.cast<String, Object?>());
        if (!l.isBlank) out.add(l);
      } on Object {
        // Lewati data rusak; turnamen lain tetap tampil.
      }
    }
    return out;
  }

  static Future<(List<League>, DateTime?)> cachedLeagues() async {
    final p = await SharedPreferences.getInstance();
    return (_parse(_decode(p.getString(_leaguesKey))), DateTime.tryParse(p.getString(_fetchedKey) ?? ''));
  }

  /// Ambil terbaru dari server lalu simpan. Melempar [TourApiError].
  static Future<List<League>> refreshLeagues() async {
    final rows = await api.fetchLeagues();
    final p = await SharedPreferences.getInstance();
    await p.setString(_leaguesKey, jsonEncode(rows));
    await p.setString(_fetchedKey, DateTime.now().toIso8601String());
    return _parse(rows);
  }

  // ----------------------------------------------------------- daftar pemain

  static Future<List<SharedPlayer>> cachedPlayers() async {
    final p = await SharedPreferences.getInstance();
    return [
      for (final x in (_decode(p.getString(_playersKey)) as List?) ?? const [])
        if (x is Map && x['nama'] != null) SharedPlayer('${x['id']}', '${x['nama']}'),
    ];
  }

  /// Sinkron Daftar Pemain; bila gagal, kembalikan salinan di HP.
  static Future<List<SharedPlayer>> syncPlayers() async {
    try {
      final list = await api.fetchPlayers();
      final p = await SharedPreferences.getInstance();
      await p.setString(
        _playersKey,
        jsonEncode([
          for (final x in list) {'id': x.id, 'nama': x.nama},
        ]),
      );
      return list;
    } on TourApiError {
      return cachedPlayers();
    }
  }

  // ------------------------------------------------------------------- sesi

  static Future<void> setSession(MandateSession? s) async {
    final p = await SharedPreferences.getInstance();
    if (s == null) {
      await p.remove(_sessionKey);
    } else {
      await p.setString(_sessionKey, jsonEncode(s.toJson()));
    }
    session.value = s;
  }

  // ----------------------------------------------------------------- antrean

  static Future<List<PendingResult>> pending() async {
    final p = await SharedPreferences.getInstance();
    return [for (final x in (_decode(p.getString(_pendingKey)) as List?) ?? const []) ?PendingResult.fromJson(x)];
  }

  static Future<void> _savePending(List<PendingResult> list) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_pendingKey, jsonEncode([for (final x in list) x.toJson()]));
    pendingCount.value = list.length;
  }

  /// Simpan hasil untuk dikirim nanti (hasil lama partai yang sama diganti).
  static Future<void> queue(PendingResult r) async {
    final list = (await pending()).where((x) => !(x.leagueId == r.leagueId && x.matchId == r.matchId)).toList()..add(r);
    await _savePending(list);
  }

  static Future<void> dropPending(PendingResult r) async {
    await _savePending((await pending()).where((x) => !(x.leagueId == r.leagueId && x.matchId == r.matchId)).toList());
  }

  /// Kirim hasil langsung. Bila tidak ada internet, masuk antrean dan
  /// mengembalikan false. Kesalahan lain dilempar.
  static Future<bool> send(PendingResult r) async {
    final s = session.value;
    if (s == null) throw TourApiError('Masuk dengan PIN mandat dulu.');
    try {
      await api.setMatch(token: s.token, leagueId: r.leagueId, matchId: r.matchId, sets: r.sets, wo: r.wo);
    } on TourApiError catch (e) {
      if (e.offline) {
        await queue(r);
        return false;
      }
      rethrow;
    }
    await dropPending(r);
    return true;
  }

  /// Coba kirim semua antrean. Mengembalikan (terkirim, gagal + pesan).
  static Future<(int, List<String>)> flush() async {
    var sent = 0;
    final errors = <String>[];
    for (final r in await pending()) {
      try {
        if (await send(r)) sent++;
      } on TourApiError catch (e) {
        errors.add('${r.label}: ${e.message}');
      }
    }
    return (sent, errors);
  }

  // ------------------------------------------------------------------ penanda

  static Future<Map<String, Object?>> _links() async {
    final p = await SharedPreferences.getInstance();
    final m = _decode(p.getString(_linksKey));
    return m is Map ? m.cast<String, Object?>() : <String, Object?>{};
  }

  static Future<void> link(String matchControllerId, TourLink l) async {
    final m = await _links();
    m[matchControllerId] = l.toJson();
    // Simpan secukupnya saja.
    while (m.length > 200) {
      m.remove(m.keys.first);
    }
    final p = await SharedPreferences.getInstance();
    await p.setString(_linksKey, jsonEncode(m));
  }

  static Future<TourLink?> linkOf(String matchControllerId) async =>
      TourLink.fromJson((await _links())[matchControllerId]);

  /// Pertandingan (id papan skor) terakhir untuk partai turnamen ini.
  static Future<String?> controllerFor(String leagueId, String matchId) async {
    String? found;
    (await _links()).forEach((k, v) {
      final l = TourLink.fromJson(v);
      if (l != null && l.leagueId == leagueId && l.matchId == matchId) found = k;
    });
    return found;
  }
}

/// Skor set papan skor → isian hasil turnamen ([slots] set).
List<List<int>?> setsFromRecap(List<({int a, int b})> recap, int slots) => [
  for (var i = 0; i < slots; i++) i < recap.length ? [recap[i].a, recap[i].b] : null,
];

/// Hasil turnamen dari server → isian.
List<List<int>?> setsFromLeague(List<SetScore?>? sets, int slots) => [
  for (var i = 0; i < slots; i++) sets != null && i < sets.length && sets[i] != null ? [sets[i]!.a, sets[i]!.b] : null,
];
