import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app/match_controller.dart';
import '../../app/stores.dart';
import '../../app/theme.dart';
import '../../rules/rules.dart';
import '../../turnamen/partai_screen.dart';
import '../../turnamen/store.dart';
import '../share/share_image.dart';
import 'score_input_sheet.dart';
import 'turn_timer.dart';
import 'widgets.dart';

class ScoreboardScreen extends StatefulWidget {
  const ScoreboardScreen({super.key, required this.controller});
  final MatchController controller;

  @override
  State<ScoreboardScreen> createState() => _ScoreboardScreenState();
}

class _ScoreboardScreenState extends State<ScoreboardScreen> {
  MatchController get c => widget.controller;
  bool _fullscreen = false;

  @override
  void initState() {
    super.initState();
    if (AppSettings.keepScreenOn) WakelockPlus.enable().catchError((_) {});
  }

  @override
  void dispose() {
    WakelockPlus.disable().catchError((_) {});
    if (_fullscreen) _restoreSystemUi();
    super.dispose();
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }

  /// Terapkan aksi, lalu tampilkan pemenang set atau tawaran kartu merah.
  Future<void> _do(MatchEvent e, {String? done}) async {
    final wasOver = c.state.setOver;
    final err = c.apply(e);
    if (err != null) return _toast(err);
    AppSettings.bump();
    if (e is ViolationCommitted && e.code == manualViolation.code && e.note != null) {
      MatchController.rememberNote(e.note!);
    }
    if (!wasOver && c.state.setOver) {
      await _showSetWinner();
    } else if (done != null) {
      _toast(done);
    }
  }

  Future<void> _openInput(Team team) async {
    if (c.state.setOver) return _showSetWinner();
    final notes = await MatchController.recentNotes();
    if (!mounted) return;
    final e = await showScoreInput(context, match: c.match, names: c.names, team: team, recentNotes: notes);
    if (e != null && mounted) await _do(e);
  }

  Future<void> _showSetWinner() async {
    final s = c.state;
    final w = s.setWinner;
    if (w == null) return;
    final last = s.setRecap.last;
    final next = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.emoji_events, color: DxColors.gold, size: 48),
        title: Text('${c.names.of(w)} menang set!'),
        content: Text(
          'Skor ${last.pointsA} - ${last.pointsB}. Total set ${s.teamA.sets} - ${s.teamB.sets}.'
          '${last.sanctionCode != null ? '\nKemenangan karena sanksi.' : ''}',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Undo')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Lanjut set berikutnya')),
        ],
      ),
    );
    if (!mounted) return;
    if (next == true) {
      c.apply(const NextSetStarted());
      _toast(c.rules.usesBalak ? 'Set baru dimulai dari Balak 0' : 'Set baru dimulai');
    } else {
      c.undo();
    }
  }

  void _undo() {
    final err = c.undo();
    _toast(err ?? 'Langkah terakhir dibatalkan');
  }

  Future<void> _confirm(String title, String body, MatchEvent e, String done) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Ya')),
        ],
      ),
    );
    if (ok == true && mounted) await _do(e, done: done);
  }

  Future<void> _reset() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.restart_alt),
              title: const Text('Ulang set ini'),
              subtitle: const Text('Poin kembali 0, jumlah set tetap'),
              onTap: () => Navigator.pop(ctx, 'set'),
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined),
              title: const Text('Ulang seluruh pertandingan'),
              subtitle: const Text('Semua poin, set, dan riwayat dihapus'),
              onTap: () => Navigator.pop(ctx, 'match'),
            ),
            if (c.rules.usesBalak && !c.rules.byBalak)
              ListTile(
                leading: const Icon(Icons.exposure_zero),
                title: const Text('Kembalikan giliran ke Balak 0'),
                subtitle: const Text('Skor tidak berubah'),
                onTap: () => Navigator.pop(ctx, 'balak'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'set':
        await _confirm(
          'Ulang set ini?',
          'Poin kedua pasangan kembali ke 0. Bisa dibatalkan dengan Undo.',
          const SetReset(),
          'Set diulang',
        );
      case 'match':
        await _confirm(
          'Ulang seluruh pertandingan?',
          'Semua poin, set, dan riwayat dihapus. Bisa dibatalkan dengan Undo.',
          const MatchReset(),
          'Pertandingan diulang',
        );
      case 'balak':
        await _do(const BalakResetToZero(), done: 'Giliran kembali ke Balak 0');
    }
  }

  Future<void> _rename() async {
    final a = TextEditingController(text: c.names.a);
    final b = TextEditingController(text: c.names.b);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nama pasangan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: a,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: 'Pasangan A (${paletteNotifier.value.a.name})'),
            ),
            TextField(
              controller: b,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: 'Pasangan B (${paletteNotifier.value.b.name})'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Navigator.pop(ctx, null),
              icon: const Icon(Icons.swap_horiz),
              label: const Text('Tukar posisi meja'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok == true) {
      c.rename(a.text, b.text);
      PlayerStore.remember([a.text, b.text]);
    }
    if (ok == null && mounted) {
      c.swapSides();
      _toast('Posisi meja ditukar');
    }
    a.dispose();
    b.dispose();
  }

  /// Simpan ke riwayat lalu kembali ke beranda.
  Future<void> _finish() async {
    final s = c.state;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.flag, color: context.dx.accent),
        title: const Text('Selesaikan pertandingan?'),
        content: Text(
          'Total set ${s.teamA.sets} - ${s.teamB.sets}. Pertandingan disimpan ke Riwayat '
          'dan bisa dibuka atau dibagikan lagi nanti.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Selesai & simpan')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await HistoryStore.add(c);
    await PlayerStore.remember([c.names.a, c.names.b]);
    await MatchController.clearSaved();
    if (!mounted) return;
    if (_fullscreen) await _restoreSystemUi();
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Pertandingan disimpan ke Riwayat'), duration: Duration(seconds: 2)));
    // Partai turnamen: langsung ke layar kirim hasil dengan skor set terisi.
    final link = await TourStore.linkOf(c.id);
    if (!mounted) return;
    if (link != null) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => KirimHasilScreen(
            leagueId: link.leagueId,
            matchId: link.matchId,
            initial: setsFromRecap([for (final x in s.setRecap) (a: x.pointsA, b: x.pointsB)], 3),
            fromScoreboard: true,
          ),
        ),
      );
      return;
    }
    Navigator.of(context).pop();
  }

  void _share() {
    shareMatch(context, state: c.state, rules: c.rules, names: c.names);
  }

  /// Countdown per langkah hanya untuk ORADO, bisa dinyalakan/dimatikan.
  bool get _showTimer => AppSettings.turnTimer && c.rules.mode == GameMode.orado;

  void _toggleTimer() {
    setState(() => AppSettings.turnTimer = !AppSettings.turnTimer);
    AppSettings.save();
    _toast(AppSettings.turnTimer ? 'Countdown aktif' : 'Countdown dimatikan');
  }

  Future<void> _toggleFullscreen() async {
    if (_fullscreen) {
      await _restoreSystemUi();
    } else {
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    }
    if (mounted) setState(() => _fullscreen = !_fullscreen);
  }

  Future<void> _restoreSystemUi() async {
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([]);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).aspectRatio > 1.2;
        return PopScope(
          canPop: !_fullscreen,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _fullscreen) _toggleFullscreen();
          },
          child: Scaffold(
            appBar: _fullscreen
                ? null
                : AppBar(
                    titleSpacing: 0,
                    title: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.asset('assets/brand/icon-app.png', width: 34, height: 34),
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: _titlePill()),
                      ],
                    ),
                    actions: [
                      IconButton(
                        tooltip: 'Layar penuh',
                        onPressed: _toggleFullscreen,
                        icon: const Icon(Icons.fullscreen),
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'Menu lain',
                        onSelected: (v) => switch (v) {
                          'reset' => _reset(),
                          'timer' => _toggleTimer(),
                          _ => _showLog(),
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(value: 'log', child: Text('Riwayat & rekap set')),
                          if (c.rules.mode == GameMode.orado)
                            CheckedPopupMenuItem(
                              value: 'timer',
                              checked: AppSettings.turnTimer,
                              child: const Text('Countdown ${AppSettings.turnTimerSeconds} detik'),
                            ),
                          const PopupMenuItem(value: 'reset', child: Text('Reset')),
                        ],
                      ),
                    ],
                  ),
            body: Container(
              decoration: BoxDecoration(
                gradient: context.dx.homeGlow == null
                    ? null
                    : RadialGradient(
                        center: const Alignment(0, -1.1),
                        radius: 1.3,
                        colors: [context.dx.homeGlow!, context.dx.bg],
                      ),
              ),
              child: SafeArea(child: wide ? _wideLayout() : _portraitLayout()),
            ),
          ),
        );
      },
    );
  }

  Widget _status({bool vertical = false, bool stone = true}) {
    final s = c.state;
    final setNo = s.teamA.sets + s.teamB.sets + (s.setOver ? 0 : 1);
    final info = Column(
      crossAxisAlignment: vertical ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(color: context.dx.accent, borderRadius: BorderRadius.circular(20)),
          child: Text(
            'SET ${setNo < 1 ? 1 : setNo}',
            style: TextStyle(
              fontFamily: kDisplayFont,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: context.dx.onAccent,
            ),
          ),
        ),
        const SizedBox(height: 6),
        if (c.rules.usesBalak)
          const Text(
            'JALAN',
            style: TextStyle(color: Color(0xFFBDB6AE), fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w700),
          ),
        Text(
          c.rules.usesBalak ? 'Balak ${s.balak}' : '${c.rules.roundWord} ${s.roundNumber}',
          style: const TextStyle(
            fontFamily: kDisplayFont,
            color: DxColors.pccGold,
            fontSize: 36,
            fontWeight: FontWeight.w800,
            height: 1.05,
          ),
        ),
        Text(_progressLabel(), style: const TextStyle(color: DxColors.goldSoft)),
      ],
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [context.dx.statusFrom, context.dx.statusTo]),
        borderRadius: BorderRadius.circular(18),
      ),
      child: vertical
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (c.rules.usesBalak && stone) ...[BalakStone(value: s.balak, width: 48), const SizedBox(height: 10)],
                info,
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (c.rules.usesBalak) ...[BalakStone(value: s.balak, width: 40), const SizedBox(width: 16)],
                Flexible(
                  child: FittedBox(fit: BoxFit.scaleDown, child: info),
                ),
              ],
            ),
    );
  }

  /// Keterangan di bawah status: target, atau urutan putaran di mode Balak 0–6.
  String _progressLabel() {
    final r = c.rules;
    if (!r.byBalak) return r.targetLabel;
    final s = c.state;
    if (s.setOver) return 'Balak 0–6 selesai';
    if (s.roundNumber <= RuleSet.cycleRounds) return 'Putaran ${s.roundNumber} dari ${RuleSet.cycleRounds}';
    return 'Seri: yang unggul langsung menang';
  }

  String _footer(Team t) {
    final r = c.rules;
    final mine = c.state.score(t).points;
    if (!r.byBalak) return 'Sisa ${(r.target - mine).clamp(0, r.target)} poin';
    final diff = mine - c.state.score(t.other).points;
    if (diff == 0) return 'Seri';
    return diff > 0 ? 'Unggul $diff' : 'Tertinggal ${-diff}';
  }

  int get _setNo {
    final s = c.state;
    final n = s.teamA.sets + s.teamB.sets + (s.setOver ? 0 : 1);
    return n < 1 ? 1 : n;
  }

  Widget _titlePill() {
    final t = context.dx;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          c.rules.targetLabel.toUpperCase(),
          style: TextStyle(
            fontFamily: kDisplayFont,
            fontWeight: FontWeight.w800,
            fontSize: 22,
            color: t.onBar,
            height: 1,
          ),
        ),
        Text(
          'Skor PCC • Set $_setNo',
          style: const TextStyle(fontSize: 11, color: DxColors.pccGold, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }

  double? _progress(Team t) {
    final r = c.rules;
    if (r.byBalak) return null;
    return c.state.score(t).points / r.target;
  }

  Widget _team(Team t, {bool big = false}) => DuelPanel(
    team: t,
    name: c.names.of(t),
    score: c.state.score(t),
    footer: _footer(t),
    progress: _progress(t),
    isSetWinner: c.state.setWinner == t,
    onTap: () => _openInput(t),
    onNameTap: _rename,
    big: big,
  );

  Future<void> _openViolation() async {
    if (c.state.setOver) return _showSetWinner();
    final notes = await MatchController.recentNotes();
    if (!mounted) return;
    final e = await showScoreInput(
      context,
      match: c.match,
      names: c.names,
      team: Team.b,
      recentNotes: notes,
      violation: true,
    );
    if (e != null && mounted) await _do(e);
  }

  /// Riwayat lengkap dan rekap set di lembar bawah.
  void _showLog() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        minChildSize: .4,
        maxChildSize: .95,
        builder: (_, scroll) => ListenableBuilder(
          listenable: c,
          builder: (_, _) => ListView(
            controller: scroll,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
            children: [_recap(), _history()],
          ),
        ),
      ),
    );
  }

  /// Chip putaran terakhir (paling baru di kiri).
  Widget _recentChips() {
    final t = context.dx;
    final items = <(String, Color)>[];
    for (final e in c.state.log.reversed) {
      if (items.length == 4) break;
      switch (e.kind) {
        case LogKind.round:
          final where = c.rules.usesBalak ? 'B${e.balak}' : 'G${e.roundNumber}';
          items.add(('$where · +${e.points}', t.team(e.team == Team.a)));
        case LogKind.violation:
          items.add((e.points > 0 ? 'Pelanggaran · +${e.points}' : 'Peringatan', t.accentText));
        case LogKind.draw:
          items.add(('Seri', t.muted));
        default:
          break;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'PUTARAN TERAKHIR',
                style: TextStyle(color: t.muted, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w600),
              ),
            ),
            TextButton(
              onPressed: _showLog,
              style: TextButton.styleFrom(foregroundColor: t.accentText, visualDensity: VisualDensity.compact),
              child: const Text('Riwayat lengkap'),
            ),
          ],
        ),
        if (items.isEmpty)
          Text(
            'Belum ada poin.',
            style: TextStyle(color: t.muted, fontSize: 13, fontStyle: FontStyle.italic),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (label, color) in items)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: .16),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withValues(alpha: .55)),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Widget _dock({bool wide = false}) {
    final t = context.dx;
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: t.dark ? Color.alphaBlend(Colors.white.withValues(alpha: .04), t.surface) : t.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: t.line),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: Row(
        children: [
          DockButton(icon: Icons.undo, label: 'Undo', onPressed: c.canUndo ? _undo : null),
          DockButton(icon: Icons.flag_outlined, label: 'Pelanggaran', onPressed: _openViolation),
          if (wide) DockButton(icon: Icons.restart_alt, label: 'Reset', onPressed: _reset),
          DockButton(icon: Icons.emoji_events_outlined, label: 'Selesai', onPressed: c.canUndo ? _finish : null),
          DockButton(
            icon: Icons.ios_share,
            label: 'Bagikan WA',
            onPressed: _share,
            color: const Color(0xFF128C4A),
            flex: 1,
          ),
          if (wide && _fullscreen)
            DockButton(icon: Icons.fullscreen_exit, label: 'Keluar', onPressed: _toggleFullscreen),
        ],
      ),
    );
  }

  Widget _portraitLayout() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(
        children: [
          _status(),
          const SizedBox(height: 10),
          if (_showTimer) ...[const TurnTimer(), const SizedBox(height: 10)],
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _team(Team.a)),
                const SizedBox(width: 10),
                Expanded(child: _team(Team.b)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Ketuk kotak pasangan untuk input poin',
            textAlign: TextAlign.center,
            style: TextStyle(color: context.dx.muted, fontSize: 12),
          ),
          const SizedBox(height: 6),
          _recentChips(),
          const SizedBox(height: 10),
          _dock(),
        ],
      ),
    );
  }

  Widget _wideLayout() {
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _team(Team.a, big: true)),
                const SizedBox(width: 10),
                SizedBox(
                  width: _showTimer ? 190 : 170,
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          // Dengan countdown, batu balak disembunyikan agar muat di layar mendatar.
                          _status(vertical: true, stone: !_showTimer),
                          if (_showTimer) ...[const SizedBox(height: 10), const TurnTimer(compact: true)],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(child: _team(Team.b, big: true)),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _dock(wide: true),
        ],
      ),
    );
  }

  Widget _recap() {
    final recap = c.state.setRecap;
    if (recap.isEmpty) return const SizedBox.shrink();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Rekap set', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 6),
            for (var i = 0; i < recap.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  'Set ${i + 1}: ${recap[i].pointsA} - ${recap[i].pointsB}  •  ${c.names.of(recap[i].winner)}'
                  '${recap[i].sanctionCode != null ? ' (sanksi)' : ''}',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _history() {
    final log = c.state.log;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Riwayat ${c.rules.roundWord}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 6),
            if (log.isEmpty)
              Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'Belum ada poin. Ketuk angka skor untuk mulai.',
                  style: TextStyle(color: context.dx.muted, fontStyle: FontStyle.italic),
                ),
              ),
            for (final e in log.reversed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 5, right: 8),
                      child: Icon(Icons.circle, size: 10, color: _logColor(e)),
                    ),
                    Expanded(child: Text(describeLog(e, c.rules, c.names))),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Color _logColor(LogEntry e) => switch (e.kind) {
    LogKind.setWon || LogKind.sanctionLoss => context.dx.accent,
    LogKind.violation => const Color(0xFFE07A2E),
    _ when e.team == Team.a => context.dx.teamA,
    _ when e.team == Team.b => context.dx.teamB,
    _ => context.dx.muted,
  };
}
