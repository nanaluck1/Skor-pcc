import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/stores.dart';
import '../../app/theme.dart';
import '../../rules/rules.dart';

/// Daftar pertandingan yang sudah selesai.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<HistoryEntry>? _items;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await HistoryStore.list();
    if (mounted) setState(() => _items = items);
  }

  Future<void> _open(HistoryEntry e) async {
    final deleted = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => HistoryDetailScreen(entry: e)));
    if (deleted == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat pertandingan')),
      body: items == null
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Belum ada pertandingan tersimpan.\nTekan "Selesai" di papan skor untuk menyimpan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.dx.muted),
                ),
              ),
            )
          : SafeArea(
              top: false,
              child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (_, i) => _HistoryTile(entry: items[i], onTap: () => _open(items[i])),
              ),
            ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.entry, required this.onTap});
  final HistoryEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final m = entry.match;
    final s = m.state;
    final winA = s.teamA.sets > s.teamB.sets;
    final winB = s.teamB.sets > s.teamA.sets;
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${m.names.of(Team.a)}  vs  ${m.names.of(Team.b)}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatDateTimeShort(m.startedAt)} • ${m.rules.title}',
                      style: TextStyle(color: context.dx.muted, fontSize: 12),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${s.teamA.sets}',
                      style: TextStyle(color: context.dx.teamA, fontWeight: winA ? FontWeight.w900 : FontWeight.w500),
                    ),
                    const TextSpan(text: ' - '),
                    TextSpan(
                      text: '${s.teamB.sets}',
                      style: TextStyle(color: context.dx.teamB, fontWeight: winB ? FontWeight.w900 : FontWeight.w500),
                    ),
                  ],
                ),
                style: const TextStyle(fontSize: 22),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Rincian satu pertandingan: rekap set dan seluruh catatan.
class HistoryDetailScreen extends StatelessWidget {
  const HistoryDetailScreen({super.key, required this.entry});
  final HistoryEntry entry;

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus pertandingan ini?'),
        content: const Text('Data yang dihapus tidak bisa dikembalikan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    await HistoryStore.delete(entry.id);
    if (context.mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final m = entry.match;
    final s = m.state;
    final recap = s.setRecap;
    void share() => SharePlus.instance.share(ShareParams(text: shareText(s, m.rules, m.names, date: m.startedAt)));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rincian pertandingan'),
        actions: [
          IconButton(tooltip: 'Bagikan ke WhatsApp', onPressed: share, icon: const Icon(Icons.share)),
          IconButton(tooltip: 'Hapus', onPressed: () => _delete(context), icon: const Icon(Icons.delete_outline)),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [context.dx.statusFrom, context.dx.statusTo]),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Text(
                    '${formatDate(m.startedAt)} • ${m.rules.title}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: DxColors.goldSoft),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(child: _side(m.names.of(Team.a), s.teamA.sets, context.dx.nameBarA)),
                      const Text(
                        'SET',
                        style: TextStyle(color: DxColors.goldSoft, fontWeight: FontWeight.w800),
                      ),
                      Expanded(child: _side(m.names.of(Team.b), s.teamB.sets, context.dx.nameBarB)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (recap.isNotEmpty || s.hasRunningSet)
              Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Rekap set', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 6),
                      for (var i = 0; i < recap.length; i++)
                        Text(
                          'Set ${i + 1}: ${recap[i].pointsA} - ${recap[i].pointsB}  •  ${m.names.of(recap[i].winner)}',
                        ),
                      if (s.hasRunningSet)
                        Text(
                          'Set ${recap.length + 1} (belum selesai): ${s.teamA.points} - ${s.teamB.points}',
                          style: TextStyle(color: context.dx.muted),
                        ),
                    ],
                  ),
                ),
              ),
            Card(
              margin: const EdgeInsets.only(bottom: 12),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Catatan permainan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 6),
                    if (s.log.isEmpty) Text('Tidak ada catatan.', style: TextStyle(color: context.dx.muted)),
                    for (final e in s.log)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(describeLog(e, m.rules, m.names)),
                      ),
                  ],
                ),
              ),
            ),
            FilledButton.icon(
              onPressed: share,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF128C4A),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
              ),
              icon: const Icon(Icons.chat),
              label: const Text('Bagikan ke WhatsApp'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _side(String name, int sets, Color color) => Column(
    children: [
      Text(
        '$sets',
        style: const TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
        child: Text(
          name,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}
