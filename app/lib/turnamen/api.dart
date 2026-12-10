import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// `true` hanya di APK "Skor PCC + Turnamen" (build dengan
/// `--dart-define=TURNAMEN=true`). APK skor saja tidak menampilkan menu turnamen.
const kTurnamen = bool.fromEnvironment('TURNAMEN');

/// Server portal PCC (Supabase "Pcc-depok"). Kunci publishable memang publik,
/// sama seperti yang dipakai halaman portal.
abstract final class TourServer {
  static const url = 'https://txlnfcenzkizdayzyxzk.supabase.co';
  static const key = 'sb_publishable_xL1S0XtQLPWUnni62a5qLQ_jH_67fwk';
}

/// Kesalahan dari server, pesannya siap ditampilkan.
class TourApiError implements Exception {
  TourApiError(this.message, {this.offline = false});
  final String message;

  /// Tidak ada koneksi (bisa dicoba lagi nanti).
  final bool offline;
  @override
  String toString() => message;
}

/// Akses REST ke Supabase tanpa paket tambahan.
class TourApi {
  TourApi({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  static const _timeout = Duration(seconds: 20);

  Map<String, String> get _headers => const {
    'apikey': TourServer.key,
    'Authorization': 'Bearer ${TourServer.key}',
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  Future<Object?> _send(Future<http.Response> Function() call) async {
    final http.Response res;
    try {
      res = await call().timeout(_timeout);
    } on TimeoutException {
      throw TourApiError('Server tidak menjawab. Cek internet lalu coba lagi.', offline: true);
    } on Exception {
      throw TourApiError('Tidak ada koneksi internet.', offline: true);
    }
    final body = res.body.isEmpty ? null : _tryJson(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return body;
    final msg = body is Map ? (body['message'] ?? body['error_description'] ?? body['error']) : null;
    throw TourApiError(msg is String && msg.isNotEmpty ? msg : 'Server menolak (kode ${res.statusCode}).');
  }

  static Object? _tryJson(String s) {
    try {
      return jsonDecode(s);
    } on FormatException {
      return s;
    }
  }

  Future<Object?> _get(String path) => _send(() => _client.get(Uri.parse('${TourServer.url}$path'), headers: _headers));

  /// Panggil fungsi RPC.
  Future<Object?> rpc(String fn, Map<String, Object?> args) => _send(
    () => _client.post(Uri.parse('${TourServer.url}/rest/v1/rpc/$fn'), headers: _headers, body: jsonEncode(args)),
  );

  /// Semua turnamen (baris mentah `{id, data, updated_at}`), terbaru dulu.
  Future<List<Map<String, Object?>>> fetchLeagues() async {
    final r = await _get('/rest/v1/pcc_league_state?select=id,data,updated_at&order=updated_at.desc');
    return [for (final x in (r as List?) ?? const []) (x as Map).cast<String, Object?>()];
  }

  /// Daftar Pemain bersama.
  Future<List<SharedPlayer>> fetchPlayers() async {
    final r = await _get('/rest/v1/pcc_players?select=id,nama&order=nama.asc');
    return [
      for (final x in (r as List?) ?? const [])
        if (x is Map && x['nama'] != null) SharedPlayer('${x['id']}', '${x['nama']}'),
    ];
  }

  Future<MandateSession?> login(String pin) async {
    final r = await rpc('pcc_mandate_login', {'p_pin': pin});
    if (r is! Map) return null;
    return MandateSession(
      token: '${r['token']}',
      nama: '${r['nama']}',
      label: '${r['label']}',
      expiresAt: DateTime.tryParse('${r['expires_at']}'),
    );
  }

  Future<void> logout(String token) => rpc('pcc_mandate_logout', {'p_token': token});

  /// Cek sesi masih berlaku. null = tidak berlaku.
  Future<String?> whoami(String token) async {
    final r = await rpc('pcc_league_whoami', {'p_token': token});
    return r is Map && r['label'] != null ? '${r['label']}' : null;
  }

  /// Kirim hasil satu partai. [sets] berisi `[a, b]` atau null per set.
  Future<void> setMatch({
    required String token,
    required String leagueId,
    required String matchId,
    required List<List<int>?> sets,
    String? wo,
  }) => rpc('pcc_league_set_match', {
    'p_token': token,
    'p_league': leagueId,
    'p_match': matchId,
    'p_sets': sets,
    'p_wo': wo,
    'p_source': 'aplikasi',
  });

  Future<List<AuditEntry>> auditLog(String token, {String? leagueId}) async {
    final r = await rpc('pcc_league_audit_list', {'p_token': token, 'p_league': leagueId, 'p_limit': 200});
    return [
      for (final x in (r as List?) ?? const [])
        if (x is Map)
          AuditEntry(
            at: DateTime.tryParse('${x['at']}')?.toLocal(),
            leagueName: '${x['league_name'] ?? ''}',
            actor: '${x['actor'] ?? ''}',
            source: '${x['source'] ?? ''}',
            detail: '${x['detail'] ?? x['action'] ?? ''}',
          ),
    ];
  }

  Future<void> savePlayer(String token, String? id, String nama) =>
      rpc('pcc_player_save', {'p_token': token, 'p_id': id, 'p_nama': nama});

  Future<void> deletePlayer(String token, String id) => rpc('pcc_player_delete', {'p_token': token, 'p_id': id});
}

class SharedPlayer {
  const SharedPlayer(this.id, this.nama);
  final String id;
  final String nama;
}

class MandateSession {
  const MandateSession({required this.token, required this.nama, required this.label, this.expiresAt});
  final String token;
  final String nama;
  final String label;
  final DateTime? expiresAt;

  Map<String, Object?> toJson() => {
    'token': token,
    'nama': nama,
    'label': label,
    'expires_at': expiresAt?.toIso8601String(),
  };

  static MandateSession? fromJson(Object? j) {
    if (j is! Map || j['token'] == null) return null;
    return MandateSession(
      token: '${j['token']}',
      nama: '${j['nama'] ?? ''}',
      label: '${j['label'] ?? ''}',
      expiresAt: DateTime.tryParse('${j['expires_at'] ?? ''}'),
    );
  }
}

class AuditEntry {
  const AuditEntry({
    this.at,
    required this.leagueName,
    required this.actor,
    required this.source,
    required this.detail,
  });
  final DateTime? at;
  final String leagueName, actor, source, detail;
}
