import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/match_controller.dart';
import '../app/stores.dart';
import '../app/theme.dart';
import '../features/new_match/new_match_screen.dart';
import '../features/scoreboard/scoreboard_screen.dart';
import 'akses.dart';
import 'api.dart';
import 'league.dart';
import 'store.dart';

Future<(League, TourMatchRef)?> _load(String leagueId, String matchId) async {
  final (list, _) = await TourStore.cachedLeagues();
  final l = list.where((x) => x.id == leagueId).firstOrNull;
  final r = l?.refById(matchId);
  return l == null || r == null ? null : (l, r);
}

/// Detail satu partai turnamen: mulai papan skor dengan nama terisi, atau isi hasil.
class PartaiScreen extends StatefulWidget {
  const PartaiScreen({super.key, required this.leagueId, required this.matchId});
  final String leagueId, matchId;

  @override
  State<PartaiScreen> createState() => _PartaiScreenState();
}

class _PartaiScreenState extends State<PartaiScreen> {
  League? _league;
  TourMatchRef? _ref;
  MatchController? _running;
  HistoryEntry? _played;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final x = await _load(widget.leagueId, widget.matchId);
    final cid = await TourStore.controllerFor(widget.leagueId, widget.matchId);
    MatchController? running;
    HistoryEntry? played;
    if (cid != null) {
      final saved = await MatchController.loadSaved();
      if (saved != null && saved.id == cid && saved.canUndo) running = saved;
      if (running == null) played = (await HistoryStore.list()).where((e) => e.match.id == cid).firstOrNull;
    }
    if (!mounted) return;
    setState(() {
      _league = x?.$1;
      _ref = x?.$2;
      _running = running;
      _played = played;
      _loaded = true;
    });
  }

  Future<void> _go(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final l = _league, r = _ref;
    if (l == null || r == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Partai')),
        body: Center(
          child: _loaded ? const Text('Partai tidak ditemukan. Muat ulang jadwal.') : const CircularProgressIndicator(),
        ),
      );
    }
    final a = l.teamName(r.a), b = l.teamName(r.b);
    final o = l.outcomeOf(r);
    final slots = l.setSlotsFor(r);
    final played = _played;
    final link = TourLink(leagueId: l.id, matchId: r.matchId, label: '${l.name} • ${r.label}', nameA: a, nameB: b);
    return Scaffold(
      appBar: AppBar(title: Text(r.label)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: DxColors.pccDark, borderRadius: BorderRadius.circular(18)),
            child: Column(
              children: [
                Text(
                  l.name.toUpperCase(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: DxColors.pccGold,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 10),
                _side(
                  a,
                  t.nameBarA,
                  o == null ? null : (o.wo ? (o.winner == 'A' ? 'WO' : '') : '${o.setsA}'),
                  o?.winner == 'A',
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text(
                    'VS',
                    style: TextStyle(color: Colors.white54, fontWeight: FontWeight.w800),
                  ),
                ),
                _side(
                  b,
                  t.nameBarB,
                  o == null ? null : (o.wo ? (o.winner == 'B' ? 'WO' : '') : '${o.setsB}'),
                  o?.winner == 'B',
                ),
                const SizedBox(height: 10),
                Text(
                  [
                    r.isKo
                        ? 'Babak gugur ${koFormatLabel(l.koBestOf)}'
                        : (slots == 2 ? '2 set, 3 poin per set' : '1 set'),
                    if (r.sets != null && r.wo == null) setsText(r.sets),
                    if (r.by.isNotEmpty) 'diisi ${r.by}',
                  ].join(' • '),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (_running != null)
            FilledButton.icon(
              onPressed: () => _go(ScoreboardScreen(controller: _running!)),
              icon: const Icon(Icons.play_arrow),
              label: const Text('LANJUTKAN PAPAN SKOR'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            )
          else
            FilledButton.icon(
              onPressed: () => _go(NewMatchScreen(nameA: a, nameB: b, tourLink: link)),
              icon: const Icon(Icons.scoreboard_outlined),
              label: Text(o == null ? 'MAIN DI PAPAN SKOR' : 'MAIN ULANG DI PAPAN SKOR'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            ),
          const SizedBox(height: 4),
          Text(
            'Nama pasangan langsung terisi. Pilih mode ORADO, PORDI, FKD atau MANUAL. '
            'Setelah papan skor diselesaikan, hasilnya bisa langsung dikirim ke turnamen.',
            style: TextStyle(color: t.muted, fontSize: 12),
          ),
          const SizedBox(height: 16),
          if (played != null) ...[
            OutlinedButton.icon(
              onPressed: () => _go(
                KirimHasilScreen(
                  leagueId: l.id,
                  matchId: r.matchId,
                  initial: setsFromRecap([
                    for (final s in played.match.state.setRecap) (a: s.pointsA, b: s.pointsB),
                  ], slots),
                ),
              ),
              icon: const Icon(Icons.cloud_upload_outlined),
              label: Text('KIRIM HASIL PAPAN SKOR (${_recapText(played.match)})'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
            const SizedBox(height: 10),
          ],
          OutlinedButton.icon(
            onPressed: () => _go(
              KirimHasilScreen(leagueId: l.id, matchId: r.matchId, initial: setsFromLeague(r.sets, slots), wo: r.wo),
            ),
            icon: const Icon(Icons.edit_note),
            label: Text(o == null && !r.started ? 'ISI HASIL LANGSUNG' : 'UBAH / BATALKAN HASIL'),
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          ),
        ],
      ),
    );
  }

  static String _recapText(MatchController m) =>
      [for (final s in m.state.setRecap) '${s.pointsA}–${s.pointsB}'].join(', ');

  Widget _side(String name, Color color, String? sets, bool win) => Row(
    children: [
      Container(
        width: 6,
        height: 34,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          name,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: kDisplayFont,
            color: Colors.white,
            fontSize: 24,
            fontWeight: win ? FontWeight.w800 : FontWeight.w700,
            height: 1.05,
          ),
        ),
      ),
      if (sets != null)
        Text(
          sets,
          style: TextStyle(
            fontFamily: kDisplayFont,
            color: win ? DxColors.pccGold : Colors.white54,
            fontSize: 34,
            fontWeight: FontWeight.w800,
          ),
        ),
    ],
  );
}

/// Isi atau ubah skor set lalu kirim ke server (antre bila tidak ada internet).
class KirimHasilScreen extends StatefulWidget {
  const KirimHasilScreen({
    super.key,
    required this.leagueId,
    required this.matchId,
    this.initial,
    this.wo,
    this.fromScoreboard = false,
  });
  final String leagueId, matchId;
  final List<List<int>?>? initial;
  final String? wo;

  /// Dibuka otomatis setelah papan skor diselesaikan.
  final bool fromScoreboard;

  @override
  State<KirimHasilScreen> createState() => _KirimHasilScreenState();
}

class _KirimHasilScreenState extends State<KirimHasilScreen> {
  League? _league;
  TourMatchRef? _ref;
  bool _loaded = false;
  final _a = <TextEditingController>[];
  final _b = <TextEditingController>[];
  String? _wo;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _wo = widget.wo;
    _load(widget.leagueId, widget.matchId).then((x) {
      if (!mounted) return;
      setState(() {
        _league = x?.$1;
        _ref = x?.$2;
        _loaded = true;
        if (x != null) {
          final n = x.$1.setSlotsFor(x.$2);
          for (var i = 0; i < n; i++) {
            final s = widget.initial != null && i < widget.initial!.length ? widget.initial![i] : null;
            _a.add(TextEditingController(text: s == null ? '' : '${s[0]}'));
            _b.add(TextEditingController(text: s == null ? '' : '${s[1]}'));
          }
        }
      });
    });
  }

  @override
  void dispose() {
    for (final c in [..._a, ..._b]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Validasi isian. Mengembalikan pesan kesalahan atau set yang siap dikirim.
  (String?, List<List<int>?>) _collect() {
    final out = <List<int>?>[];
    if (_wo != null) return (null, out);
    for (var i = 0; i < _a.length; i++) {
      final ta = _a[i].text.trim(), tb = _b[i].text.trim();
      if (ta.isEmpty && tb.isEmpty) {
        out.add(null);
        continue;
      }
      final x = int.tryParse(ta), y = int.tryParse(tb);
      if (x == null || y == null || x < 0 || y < 0 || x > 9999 || y > 9999) {
        return ('Skor set ${i + 1} belum lengkap atau bukan angka.', out);
      }
      out.add([x, y]);
    }
    if (out.every((s) => s == null)) return ('Isi minimal satu set, atau pilih WO.', out);
    return (null, out);
  }

  /// Hapus hasil partai ini di server (kembali "belum main").
  Future<void> _clear() async {
    final l = _league, r = _ref;
    if (l == null || r == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.undo),
        title: const Text('Batalkan hasil partai ini?'),
        content: Text(
          'Skor ${l.teamName(r.a)} vs ${l.teamName(r.b)} dihapus dan partai kembali "belum main". '
          '${r.isKo ? 'Partai babak berikutnya yang memakai pemenang partai ini ikut dikosongkan. ' : ''}'
          'Pembatalan tercatat di log.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Tidak')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ya, batalkan')),
        ],
      ),
    );
    if (ok == true) await _submit(clear: true);
  }

  Future<void> _submit({bool clear = false}) async {
    final l = _league, r = _ref;
    if (l == null || r == null) return;
    var (err, sets) = _collect();
    if (clear) {
      err = null;
      sets = const [];
      _wo = null;
    }
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    if (TourStore.session.value == null) {
      await showTourAccessSheet(context, leagueId: l.id);
      if (!mounted || TourStore.session.value == null) return;
    }
    setState(() => _busy = true);
    final pr = PendingResult(
      leagueId: l.id,
      matchId: r.matchId,
      label: '${l.teamName(r.a)} vs ${l.teamName(r.b)}',
      sets: sets,
      wo: _wo,
      savedAt: DateTime.now(),
    );
    try {
      final sent = await TourStore.send(pr);
      if (sent) {
        try {
          await TourStore.refreshLeagues();
        } on TourApiError {
          // Hasil sudah terkirim; jadwal diperbarui saat muat ulang.
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sent
                ? (clear ? 'Hasil partai dibatalkan.' : 'Hasil terkirim ke turnamen.')
                : 'Tidak ada internet. ${clear ? 'Pembatalan' : 'Hasil'} disimpan di HP dan dikirim saat online (menu Turnamen).',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } on TourApiError catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Hasil belum terkirim'),
          content: Text(e.message),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final l = _league, r = _ref;
    if (l == null || r == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kirim hasil')),
        body: Center(
          child: _loaded ? const Text('Partai tidak ditemukan. Muat ulang jadwal.') : const CircularProgressIndicator(),
        ),
      );
    }
    final a = l.teamName(r.a), b = l.teamName(r.b);
    final legacyKo = r.isKo && l.koBestOf == 2;
    return Scaffold(
      appBar: AppBar(title: const Text('Kirim hasil')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${l.name} • ${r.label}',
            style: TextStyle(color: t.muted, fontSize: 12, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            '$a  vs  $b',
            style: TextStyle(color: t.text, fontSize: 18, fontWeight: FontWeight.w800),
          ),
          if (widget.fromScoreboard) ...[
            const SizedBox(height: 8),
            Text(
              'Skor diambil dari papan skor. Periksa dulu sebelum dikirim.',
              style: TextStyle(color: t.accentText, fontSize: 13),
            ),
          ],
          if (legacyKo) ...[
            const SizedBox(height: 12),
            Text(
              'Babak gugur ini memakai format lama (2 set + agregat), hasilnya diisi lewat portal.',
              style: TextStyle(color: t.primary),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              const SizedBox(width: 56),
              Expanded(child: _teamHead(a, t.teamA)),
              const SizedBox(width: 12),
              Expanded(child: _teamHead(b, t.teamB)),
            ],
          ),
          for (var i = 0; i < _a.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 56,
                    child: Text(
                      'Set ${i + 1}',
                      style: TextStyle(color: t.text, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Expanded(child: _num(_a[i])),
                  const SizedBox(width: 12),
                  Expanded(child: _num(_b[i])),
                ],
              ),
            ),
          if (r.isKo && l.koBestOf == 3)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('BO3: set 3 dikosongkan bila sudah 2–0.', style: TextStyle(color: t.muted, fontSize: 12)),
            ),
          const SizedBox(height: 20),
          Text(
            'Menang WO',
            style: TextStyle(color: t.text, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: const Text('Tidak'),
                selected: _wo == null,
                onSelected: (_) => setState(() => _wo = null),
              ),
              ChoiceChip(label: Text(a), selected: _wo == 'A', onSelected: (_) => setState(() => _wo = 'A')),
              ChoiceChip(label: Text(b), selected: _wo == 'B', onSelected: (_) => setState(() => _wo = 'B')),
            ],
          ),
          const SizedBox(height: 28),
          ValueListenableBuilder(
            valueListenable: TourStore.session,
            builder: (_, s, _) => Text(
              s == null ? 'Perlu PIN mandat dari Ketua untuk mengirim hasil.' : 'Dikirim sebagai ${s.label}.',
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _busy || legacyKo ? null : _submit,
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send),
            label: const Text('KIRIM KE TURNAMEN'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
          ),
          if (r.started && !legacyKo) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _clear,
              icon: const Icon(Icons.undo),
              label: const Text('BATALKAN HASIL'),
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            ),
            const SizedBox(height: 4),
            Text(
              'Menghapus skor yang sudah terkirim, partai kembali "belum main".',
              style: TextStyle(color: t.muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _teamHead(String name, Color c) => Row(
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: context.dx.text, fontWeight: FontWeight.w700, fontSize: 13),
        ),
      ),
    ],
  );

  Widget _num(TextEditingController c) => TextField(
    controller: c,
    enabled: _wo == null,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
    textAlign: TextAlign.center,
    style: const TextStyle(fontFamily: kDisplayFont, fontSize: 24, fontWeight: FontWeight.w800),
    decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true, hintText: '–'),
  );
}
