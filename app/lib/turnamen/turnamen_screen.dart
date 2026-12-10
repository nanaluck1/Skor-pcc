import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../app/theme.dart';
import '../rules/rules.dart';
import 'akses.dart';
import 'api.dart';
import 'league.dart';
import 'partai_screen.dart';
import 'share_tour.dart';
import 'store.dart';

const _pickKey = 'pcc_tour_selected_v1';

/// Menu Turnamen: pilih turnamen, lalu Klasemen / Jadwal / Bagan.
class TurnamenScreen extends StatefulWidget {
  const TurnamenScreen({super.key});

  @override
  State<TurnamenScreen> createState() => _TurnamenScreenState();
}

class _TurnamenScreenState extends State<TurnamenScreen> {
  List<League> _leagues = const [];
  String? _selected;
  DateTime? _fetched;
  bool _loading = true;
  String? _error;

  League? get _league => _leagues.where((l) => l.id == _selected).firstOrNull ?? _leagues.firstOrNull;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final p = await SharedPreferences.getInstance();
    final (cached, at) = await TourStore.cachedLeagues();
    if (!mounted) return;
    setState(() {
      _selected = p.getString(_pickKey);
      _leagues = cached;
      _fetched = at;
    });
    await _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await TourStore.refreshLeagues();
      if (!mounted) return;
      setState(() {
        _leagues = list;
        _fetched = DateTime.now();
      });
      if (TourStore.pendingCount.value > 0 && TourStore.session.value != null) await _flush(quiet: true);
    } on TourApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _flush({bool quiet = false}) async {
    final (sent, errors) = await TourStore.flush();
    if (!mounted) return;
    if (sent > 0) {
      final list = await TourStore.refreshLeagues().catchError((_) => _leagues);
      if (mounted) setState(() => _leagues = list);
    }
    if (!mounted || (quiet && errors.isEmpty && sent == 0)) return;
    final left = TourStore.pendingCount.value;
    final msg = [
      if (sent > 0) '$sent hasil terkirim.',
      ...errors,
      if (errors.isEmpty && left > 0) 'Masih belum ada koneksi. $left hasil menunggu.',
    ].join('\n');
    if (msg.isNotEmpty) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pick(String id) async {
    setState(() => _selected = id);
    final p = await SharedPreferences.getInstance();
    await p.setString(_pickKey, id);
  }

  Future<void> _openMatch(League l, TourMatchRef r) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PartaiScreen(leagueId: l.id, matchId: r.matchId),
      ),
    );
    final (cached, _) = await TourStore.cachedLeagues();
    if (mounted) setState(() => _leagues = cached);
  }

  @override
  Widget build(BuildContext context) {
    final l = _league;
    final tabs = <(String, Widget)>[
      if (l != null && l.type != TourType.gugur) ('Klasemen', _StandingsView(league: l)),
      if (l != null && l.matches.isNotEmpty) ('Jadwal', _ScheduleView(league: l, onTap: (r) => _openMatch(l, r))),
      if (l != null && l.hasKo) ('Bagan', _BracketView(league: l, onTap: (r) => _openMatch(l, r))),
    ];
    return DefaultTabController(
      key: ValueKey('${l?.id}-${tabs.length}'),
      length: tabs.isEmpty ? 1 : tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Turnamen'),
          actions: [
            if (l != null)
              IconButton(
                tooltip: 'Bagikan',
                icon: const Icon(Icons.share_outlined),
                onPressed: () => shareTournament(context, l),
              ),
            IconButton(
              tooltip: 'Muat ulang',
              icon: _loading
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh),
              onPressed: _loading ? null : _refresh,
            ),
            ValueListenableBuilder(
              valueListenable: TourStore.session,
              builder: (_, s, _) => IconButton(
                tooltip: s == null ? 'Masuk PIN mandat' : s.label,
                icon: Icon(
                  s == null ? Icons.lock_outline : Icons.verified_user,
                  color: s == null ? null : DxColors.pccGold,
                ),
                onPressed: () => showTourAccessSheet(context, leagueId: l?.id),
              ),
            ),
          ],
          bottom: tabs.length < 2
              ? null
              : TabBar(
                  labelColor: DxColors.pccGold,
                  unselectedLabelColor: Colors.white70,
                  indicatorColor: DxColors.pccGold,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w800),
                  tabs: [for (final t in tabs) Tab(text: t.$1)],
                ),
        ),
        body: Column(
          children: [
            if (l != null) _LeagueHeader(league: l, leagues: _leagues, onPick: _pick),
            ValueListenableBuilder(
              valueListenable: TourStore.pendingCount,
              builder: (_, n, _) => n == 0
                  ? const SizedBox.shrink()
                  : MaterialBanner(
                      content: Text('$n hasil belum terkirim (tidak ada internet saat disimpan).'),
                      leading: const Icon(Icons.cloud_upload_outlined),
                      actions: [TextButton(onPressed: _flush, child: const Text('KIRIM SEKARANG'))],
                    ),
            ),
            if (_error != null)
              Container(
                width: double.infinity,
                color: context.dx.line.withValues(alpha: .4),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Text(
                  _leagues.isEmpty
                      ? _error!
                      : '$_error Menampilkan data terakhir${_fetched == null ? '' : ' (${formatDateTimeShort(_fetched!)})'}.',
                  style: TextStyle(color: context.dx.muted, fontSize: 12),
                ),
              ),
            Expanded(
              child: l == null
                  ? _Empty(loading: _loading)
                  : tabs.isEmpty
                  ? const _Empty(loading: false, text: 'Turnamen ini belum punya jadwal.')
                  : tabs.length == 1
                  ? tabs.first.$2
                  : TabBarView(children: [for (final t in tabs) t.$2]),
            ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.loading, this.text});
  final bool loading;
  final String? text;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: loading
          ? const CircularProgressIndicator()
          : Text(
              text ?? 'Belum ada turnamen yang berjalan.\n\nSkor PCC tetap bisa dipakai seperti biasa dari Beranda.',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.dx.muted),
            ),
    ),
  );
}

class _LeagueHeader extends StatelessWidget {
  const _LeagueHeader({required this.league, required this.leagues, required this.onPick});
  final League league;
  final List<League> leagues;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final l = league;
    final champ = l.champion;
    final p = l.progress, kp = l.koProgress;
    final info = [
      tourTypeLabel(l.type),
      if (l.type != TourType.gugur) l.format == 2 ? '2 set (3 poin per set)' : '1 set',
      if (l.hasKo) 'Gugur ${koFormatLabel(l.koBestOf)}',
      if (p.total > 0) '${p.done}/${p.total} partai',
      if (kp.total > 0) 'Gugur ${kp.done}/${kp.total}',
    ].join(' • ');
    return Material(
      color: DxColors.pccDark,
      child: InkWell(
        onTap: leagues.length < 2
            ? null
            : () async {
                final id = await showModalBottomSheet<String>(
                  context: context,
                  showDragHandle: true,
                  builder: (ctx) => SafeArea(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final x in leagues)
                          ListTile(
                            title: Text(x.name),
                            subtitle: Text(tourTypeLabel(x.type)),
                            trailing: x.id == l.id ? const Icon(Icons.check) : null,
                            onTap: () => Navigator.pop(ctx, x.id),
                          ),
                      ],
                    ),
                  ),
                );
                if (id != null) onPick(id);
              },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l.name.toUpperCase(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                        color: Colors.white,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      info,
                      style: const TextStyle(color: DxColors.pccGold, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    if (champ != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        '🏆 Juara: ${l.teamName(champ)}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ],
                ),
              ),
              if (leagues.length > 1) const Icon(Icons.unfold_more, color: Colors.white70),
            ],
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ klasemen

class _StandingsView extends StatelessWidget {
  const _StandingsView({required this.league});
  final League league;

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final sections = league.standings;
    TextStyle head = TextStyle(color: t.muted, fontSize: 11, fontWeight: FontWeight.w700);
    Widget cell(String s, {TextStyle? style, TextAlign align = TextAlign.center}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 3),
      child: Text(s, textAlign: align, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      children: [
        for (final sec in sections) ...[
          if (sec.title.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
              child: Text(
                sec.title,
                style: TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w800, fontSize: 20, color: t.text),
              ),
            ),
          Container(
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.line),
            ),
            clipBehavior: Clip.antiAlias,
            child: Table(
              columnWidths: const {
                0: FixedColumnWidth(28),
                1: FlexColumnWidth(),
                2: FixedColumnWidth(36),
                3: FixedColumnWidth(28),
                4: FixedColumnWidth(28),
                5: FixedColumnWidth(40),
                6: FixedColumnWidth(42),
              },
              children: [
                TableRow(
                  decoration: BoxDecoration(color: t.line.withValues(alpha: .35)),
                  children: [
                    cell('#', style: head),
                    cell('PASANGAN', style: head, align: TextAlign.left),
                    cell('MAIN', style: head),
                    cell('M', style: head),
                    cell('K', style: head),
                    cell('+/-', style: head),
                    cell('POIN', style: head),
                  ],
                ),
                for (var i = 0; i < sec.rows.length; i++)
                  TableRow(
                    decoration: BoxDecoration(
                      color: sec.advance > 0 && i < sec.advance ? DxColors.pccGold.withValues(alpha: .12) : null,
                      border: Border(top: BorderSide(color: t.line.withValues(alpha: .6))),
                    ),
                    children: [
                      cell(
                        '${i + 1}',
                        style: TextStyle(color: t.muted, fontWeight: FontWeight.w700),
                      ),
                      cell(
                        sec.rows[i].name,
                        style: TextStyle(color: t.text, fontWeight: FontWeight.w700),
                        align: TextAlign.left,
                      ),
                      cell('${sec.rows[i].played}', style: TextStyle(color: t.text)),
                      cell('${sec.rows[i].won}', style: TextStyle(color: t.text)),
                      cell('${sec.rows[i].lost}', style: TextStyle(color: t.text)),
                      cell(_signed(sec.rows[i].pointDiff), style: TextStyle(color: t.muted, fontSize: 12)),
                      cell(
                        '${sec.rows[i].pts}',
                        style: TextStyle(
                          fontFamily: kDisplayFont,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color: t.primary,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
        ],
        Padding(
          padding: const EdgeInsets.all(4),
          child: Text(
            'M/K = set menang/kalah. Poin: 3 per set yang dimenangkan. '
            '${sections.any((s) => s.advance > 0) ? 'Baris emas = lolos ke babak gugur. ' : ''}'
            'Urutan: poin, selisih set, selisih angka, adu langsung.',
            style: TextStyle(color: t.muted, fontSize: 12),
          ),
        ),
      ],
    );
  }
}

String _signed(int n) => n > 0 ? '+$n' : '$n';

// -------------------------------------------------------------------- jadwal

enum _Filter { belum, selesai, semua }

/// Pilihan filter jadwal terakhir (tetap selama aplikasi terbuka).
_Filter? _lastFilter;

class _ScheduleView extends StatefulWidget {
  const _ScheduleView({required this.league, required this.onTap});
  final League league;
  final ValueChanged<TourMatchRef> onTap;

  @override
  State<_ScheduleView> createState() => _ScheduleViewState();
}

class _ScheduleViewState extends State<_ScheduleView> {
  final _search = TextEditingController();
  late _Filter _filter;

  @override
  void initState() {
    super.initState();
    final l = widget.league;
    final anyOpen = l.allMatchRefs.any((r) => !r.isKo && l.outcomeOf(r) == null);
    // Default: langsung tampilkan partai yang belum main.
    _filter = _lastFilter ?? (anyOpen ? _Filter.belum : _Filter.semua);
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final league = widget.league;
    final all = league.allMatchRefs.where((r) => !r.isKo).toList();
    bool done(TourMatchRef r) => league.outcomeOf(r) != null;
    final nBelum = all.where((r) => !done(r)).length;
    final nSelesai = all.length - nBelum;
    final q = _search.text.trim().toLowerCase();
    final refs = all.where((r) {
      if (_filter == _Filter.belum && done(r)) return false;
      if (_filter == _Filter.selesai && !done(r)) return false;
      if (q.isEmpty) return true;
      return '${league.teamName(r.a)} ${league.teamName(r.b)}'.toLowerCase().contains(q);
    }).toList();
    final days = refs.map((r) => r.day ?? 1).toSet().toList()..sort();
    if (_filter == _Filter.selesai) days.sort((a, b) => b.compareTo(a));
    void pick(_Filter f) => setState(() => _filter = _lastFilter = f);
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        Wrap(
          spacing: 6,
          children: [
            ChoiceChip(
              label: Text('Belum main ($nBelum)'),
              selected: _filter == _Filter.belum,
              onSelected: (_) => pick(_Filter.belum),
            ),
            ChoiceChip(
              label: Text('Selesai ($nSelesai)'),
              selected: _filter == _Filter.selesai,
              onSelected: (_) => pick(_Filter.selesai),
            ),
            ChoiceChip(
              label: const Text('Semua'),
              selected: _filter == _Filter.semua,
              onSelected: (_) => pick(_Filter.semua),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            isDense: true,
            prefixIcon: const Icon(Icons.search),
            hintText: 'Cari nama pasangan',
            border: const OutlineInputBorder(),
            suffixIcon: q.isEmpty
                ? null
                : IconButton(icon: const Icon(Icons.close), onPressed: () => setState(_search.clear)),
          ),
        ),
        if (refs.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              q.isNotEmpty
                  ? 'Tidak ada partai dengan nama itu.'
                  : _filter == _Filter.belum
                  ? 'Semua partai sudah selesai.'
                  : 'Belum ada partai yang selesai.',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.muted),
            ),
          ),
        for (final d in days) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
            child: Text(
              'PEKAN $d${league.dayDates[d] == null ? '' : ' • ${formatDayDate(league.dayDates[d]!)}'}',
              style: TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w800, fontSize: 18, color: t.text),
            ),
          ),
          for (final r in refs.where((x) => (x.day ?? 1) == d))
            MatchTile(
              league: league,
              r: r,
              showLabel: league.type == TourType.grup,
              labelText: r.label.split(' • ').first,
              onTap: () => widget.onTap(r),
            ),
        ],
      ],
    );
  }
}

/// Satu baris partai: nama, skor/status.
class MatchTile extends StatelessWidget {
  const MatchTile({
    super.key,
    required this.league,
    required this.r,
    this.onTap,
    this.showLabel = true,
    this.labelText,
  });
  final String? labelText;
  final League league;
  final TourMatchRef r;
  final VoidCallback? onTap;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final o = league.outcomeOf(r);
    final a = r.a == null ? 'Menunggu' : league.teamName(r.a);
    final b = r.b == null ? 'Menunggu' : league.teamName(r.b);
    TextStyle name(bool win) => TextStyle(
      color: r.a == null && r.b == null ? t.muted : t.text,
      fontWeight: win ? FontWeight.w800 : FontWeight.w600,
    );
    final status = o != null
        ? (o.wo ? 'WO' : setsText(r.sets))
        : r.started
        ? 'Berjalan: ${setsText(r.sets)}'
        : 'Belum main';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: t.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: r.ready ? onTap : null,
          child: Ink(
            padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: t.line),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showLabel)
                        Text(
                          labelText ?? r.label,
                          style: TextStyle(color: t.muted, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: t.teamA, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(a, maxLines: 1, overflow: TextOverflow.ellipsis, style: name(o?.winner == 'A')),
                          ),
                          if (o != null)
                            _setsBadge(context, o.wo ? (o.winner == 'A' ? 'W' : '-') : '${o.setsA}', o.winner == 'A'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: t.teamB, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(b, maxLines: 1, overflow: TextOverflow.ellipsis, style: name(o?.winner == 'B')),
                          ),
                          if (o != null)
                            _setsBadge(context, o.wo ? (o.winner == 'B' ? 'W' : '-') : '${o.setsB}', o.winner == 'B'),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        status,
                        style: TextStyle(
                          color: o != null ? t.muted : (r.started ? t.accentText : t.muted),
                          fontSize: 12,
                          fontStyle: o == null && !r.started ? FontStyle.italic : null,
                        ),
                      ),
                    ],
                  ),
                ),
                if (r.ready && onTap != null) Icon(Icons.chevron_right, color: t.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _setsBadge(BuildContext context, String s, bool win) => Container(
    width: 28,
    alignment: Alignment.center,
    child: Text(
      s,
      style: TextStyle(
        fontFamily: kDisplayFont,
        fontWeight: FontWeight.w800,
        fontSize: 18,
        color: win ? context.dx.primary : context.dx.muted,
      ),
    ),
  );
}

// --------------------------------------------------------------------- bagan

class _BracketView extends StatelessWidget {
  const _BracketView({required this.league, required this.onTap});
  final League league;
  final ValueChanged<TourMatchRef> onTap;

  @override
  Widget build(BuildContext context) {
    final refs = league.allMatchRefs.where((r) => r.isKo).toList();
    final byes = <String>[
      for (final m in league.koRounds.isEmpty ? const <KoMatch>[] : league.koRounds.first.matches)
        if (m.bye && (m.a ?? m.b) != null) league.teamName(m.a ?? m.b),
    ];
    final labels = [for (final r in league.koRounds) r.name, if (league.koThird != null) 'Perebutan Juara 3'];
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
          child: Text(
            'Babak gugur ${koFormatLabel(league.koBestOf)}',
            style: TextStyle(color: context.dx.muted, fontSize: 12),
          ),
        ),
        for (final lab in labels) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
            child: Text(
              lab.toUpperCase(),
              style: TextStyle(
                fontFamily: kDisplayFont,
                fontWeight: FontWeight.w800,
                fontSize: 18,
                color: context.dx.text,
              ),
            ),
          ),
          for (final r in refs.where((x) => x.label == lab))
            MatchTile(league: league, r: r, showLabel: false, onTap: () => onTap(r)),
          if (lab == labels.first && byes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text(
                'Langsung lolos (bye): ${byes.join(', ')}',
                style: TextStyle(color: context.dx.muted, fontSize: 12),
              ),
            ),
        ],
      ],
    );
  }
}
