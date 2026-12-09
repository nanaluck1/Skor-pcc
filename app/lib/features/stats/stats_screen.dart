import 'package:material_ui/material_ui.dart';

import '../../app/stats.dart';
import '../../app/stores.dart';
import '../../app/theme.dart';

enum _Period { all, month, week }

/// Statistik dari riwayat: pasangan dan pemain, menang/kalah, rekan terbaik.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  List<HistoryEntry>? _history;
  _Period _period = _Period.all;
  bool _players = false;

  @override
  void initState() {
    super.initState();
    HistoryStore.list().then((h) {
      if (mounted) setState(() => _history = h);
    });
  }

  DateTime? get _since {
    final now = DateTime.now();
    return switch (_period) {
      _Period.all => null,
      _Period.month => DateTime(now.year, now.month),
      _Period.week => DateTime(now.year, now.month, now.day).subtract(const Duration(days: 6)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final history = _history;
    final stats = history == null ? null : computeStats(history, since: _since);
    final list = stats == null ? const <StatRecord>[] : (_players ? stats.players : stats.pairs);
    return Scaffold(
      appBar: AppBar(title: const Text('Statistik')),
      body: stats == null
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
                children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Pasangan'), icon: Icon(Icons.groups_outlined)),
                      ButtonSegment(value: true, label: Text('Pemain'), icon: Icon(Icons.person_outline)),
                    ],
                    selected: {_players},
                    onSelectionChanged: (v) {
                      AppSettings.tap();
                      setState(() => _players = v.first);
                    },
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final (p, label) in [
                        (_Period.all, 'Semua'),
                        (_Period.month, 'Bulan ini'),
                        (_Period.week, '7 hari'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: _period == p,
                          onSelected: (_) => setState(() => _period = p),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text('${stats.matches} pertandingan dihitung', style: TextStyle(color: t.muted, fontSize: 12)),
                  const SizedBox(height: 10),
                  if (list.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        _players
                            ? 'Belum ada data pemain.\nTulis nama pasangan seperti "Andi & Budi" supaya tiap pemain ikut dihitung.'
                            : 'Belum ada data.\nSelesaikan pertandingan dengan nama pasangan supaya statistik muncul.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: t.muted),
                      ),
                    ),
                  for (final (i, r) in list.indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _StatTile(rank: i + 1, record: r, showPartner: _players),
                    ),
                  if (!_players && list.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Tips: tulis nama pasangan seperti "Andi & Budi" supaya statistik per pemain ikut terisi.',
                        style: TextStyle(color: t.muted, fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.rank, required this.record, required this.showPartner});
  final int rank;
  final StatRecord record;
  final bool showPartner;

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final r = record;
    final partner = showPartner ? r.bestPartner : null;
    final medal = rank <= 3 && r.won > 0;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
        child: Row(
          children: [
            CircleAvatar(
              radius: 17,
              backgroundColor: medal ? t.accent : t.line,
              foregroundColor: medal ? t.onAccent : t.text,
              child: Text('$rank', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: t.text),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${r.played} main · ${r.won} menang · ${r.lost} kalah${r.drawn > 0 ? ' · ${r.drawn} seri' : ''}',
                    style: TextStyle(color: t.muted, fontSize: 13),
                  ),
                  Text('Set ${r.setsWon}–${r.setsLost}', style: TextStyle(color: t.muted, fontSize: 12)),
                  if (partner != null && partner.$3 > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        partner.$2 > 0
                            ? 'Rekan terbaik: ${partner.$1} (${partner.$2} menang dari ${partner.$3})'
                            : 'Rekan tersering: ${partner.$1} (${partner.$3} main)',
                        style: TextStyle(color: t.accentText, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              children: [
                Text(
                  '${r.winRate}%',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 20, color: t.accentText),
                ),
                Text('menang', style: TextStyle(color: t.muted, fontSize: 11)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
