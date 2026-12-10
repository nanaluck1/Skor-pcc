import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import 'league.dart';
import 'store.dart';

/// Kartu Turnamen di beranda (hanya APK Skor PCC + Turnamen).
class TourHomeCard extends StatefulWidget {
  const TourHomeCard({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  State<TourHomeCard> createState() => _TourHomeCardState();
}

class _TourHomeCardState extends State<TourHomeCard> {
  List<League> _leagues = const [];

  @override
  void initState() {
    super.initState();
    TourStore.cachedLeagues()
        .then((x) {
          if (mounted) setState(() => _leagues = x.$1);
          return TourStore.refreshLeagues();
        })
        .then((list) {
          if (mounted) setState(() => _leagues = list);
        })
        .catchError((_) {});
  }

  @override
  Widget build(BuildContext context) {
    final running = _leagues.where((l) {
      final p = l.progress, k = l.koProgress;
      return l.champion == null && (p.done < p.total || k.done < k.total);
    }).toList();
    final l = running.firstOrNull;
    final sub = l == null
        ? 'Tidak ada turnamen berjalan. Lihat klasemen dan hasil turnamen sebelumnya.'
        : [
            l.name,
            if (l.progress.total > 0) '${l.progress.done}/${l.progress.total} partai',
            if (l.koProgress.total > 0 && l.koProgress.done > 0) 'gugur ${l.koProgress.done}/${l.koProgress.total}',
          ].join(' • ');
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: widget.onTap,
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            color: DxColors.pccDark,
            border: Border.all(color: DxColors.pccGold, width: 1.5),
          ),
          child: Row(
            children: [
              const Icon(Icons.emoji_events, color: DxColors.pccGold, size: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l == null ? 'TURNAMEN' : 'TURNAMEN BERJALAN',
                      style: const TextStyle(
                        fontFamily: kDisplayFont,
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        height: 1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sub,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    ValueListenableBuilder(
                      valueListenable: TourStore.pendingCount,
                      builder: (_, n, _) => n == 0
                          ? const SizedBox.shrink()
                          : Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                '$n hasil belum terkirim',
                                style: const TextStyle(
                                  color: DxColors.pccGold,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white70),
            ],
          ),
        ),
      ),
    );
  }
}
