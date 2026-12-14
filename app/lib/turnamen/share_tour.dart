import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../app/theme.dart';
import '../features/share/share_image.dart';
import '../rules/rules.dart';
import 'league.dart';

/// Apa yang dibagikan.
sealed class TourShareItem {
  const TourShareItem();
}

class ShareStandings extends TourShareItem {
  const ShareStandings();
}

class ShareDay extends TourShareItem {
  const ShareDay(this.day);
  final int day;
}

class ShareBracket extends TourShareItem {
  const ShareBracket();
}

enum MatchStatus { belum, selesai, semua }

/// Semua partai (grup/liga dan gugur) menurut status: belum main / belum
/// tuntas, sudah selesai, atau semua.
class ShareStatus extends TourShareItem {
  const ShareStatus(this.status);
  final MatchStatus status;
}

/// Partai menurut status, dikelompokkan per pekan lalu babak gugur: (judul, partai).
List<(String, List<TourMatchRef>)> statusSections(League l, MatchStatus status) {
  final out = <(String, List<TourMatchRef>)>[];
  final open = l.allMatchRefs.where((r) {
    final done = l.outcomeOf(r) != null;
    return switch (status) {
      MatchStatus.belum => !done,
      MatchStatus.selesai => done,
      MatchStatus.semua => true,
    };
  }).toList();
  final days = {for (final r in open.where((r) => !r.isKo)) r.day ?? 1}.toList()..sort();
  for (final d in days) {
    out.add((
      'Pekan $d${l.dayDates[d] == null ? '' : ' • ${formatDate(l.dayDates[d]!)}'}',
      [
        for (final r in open)
          if (!r.isKo && (r.day ?? 1) == d) r,
      ],
    ));
  }
  final ko = open.where((r) => r.isKo && r.ready).toList();
  for (final lab in {for (final r in ko) r.label}) {
    out.add((
      lab,
      [
        for (final r in ko)
          if (r.label == lab) r,
      ],
    ));
  }
  return out;
}

/// Pilih klasemen / jadwal per pekan / bagan, lalu gambar atau teks.
Future<void> shareTournament(BuildContext context, League l) async {
  final days = {for (final m in l.matches) m.day}.toList()..sort();
  int count(MatchStatus st) => statusSections(l, st).fold<int>(0, (a, s) => a + s.$2.length);
  final nOpen = count(MatchStatus.belum), nDone = count(MatchStatus.selesai);
  final items = <(TourShareItem, String, IconData)>[
    if (nOpen > 0)
      (const ShareStatus(MatchStatus.belum), 'Partai belum main / belum tuntas ($nOpen)', Icons.pending_actions),
    if (nDone > 0) (const ShareStatus(MatchStatus.selesai), 'Partai sudah selesai ($nDone)', Icons.task_alt),
    if (nOpen > 0 && nDone > 0)
      (const ShareStatus(MatchStatus.semua), 'Semua partai (${nOpen + nDone})', Icons.list_alt),
    if (l.type != TourType.gugur) (const ShareStandings(), 'Klasemen', Icons.leaderboard_outlined),
    for (final d in days)
      (
        ShareDay(d),
        'Jadwal & hasil Pekan $d${l.dayDates[d] == null ? '' : ' (${formatDate(l.dayDates[d]!)})'}',
        Icons.event_note,
      ),
    if (l.hasKo) (const ShareBracket(), 'Bagan babak gugur', Icons.account_tree_outlined),
  ];
  final picked = await showModalBottomSheet<(TourShareItem, ShareKind)>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .75),
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Bagikan turnamen', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            for (final (item, label, icon) in items)
              ListTile(
                leading: Icon(icon),
                title: Text(label),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Gambar',
                      icon: const Icon(Icons.image_outlined),
                      onPressed: () => Navigator.pop(ctx, (item, ShareKind.image)),
                    ),
                    IconButton(
                      tooltip: 'Teks',
                      icon: const Icon(Icons.notes),
                      onPressed: () => Navigator.pop(ctx, (item, ShareKind.text)),
                    ),
                  ],
                ),
                onTap: () => Navigator.pop(ctx, (item, ShareKind.image)),
              ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Text('Ketuk baris untuk gambar, atau pilih ikon gambar / teks.', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    ),
  );
  if (picked == null || !context.mounted) return;
  final (item, kind) = picked;
  if (kind == ShareKind.text) {
    await SharePlus.instance.share(ShareParams(text: tourShareText(l, item)));
    return;
  }
  final view = View.of(context);
  try {
    final logo = await loadShareLogo();
    final card = TourShareCard(league: l, item: item, logo: logo);
    final png = await renderWidgetToPng(card, view: view, size: card.size, pixelRatio: 2);
    final slug = switch (item) {
      ShareStandings() => 'klasemen',
      ShareDay(:final day) => 'pekan-$day',
      ShareBracket() => 'bagan',
      ShareStatus(:final status) => switch (status) {
        MatchStatus.belum => 'belum-main',
        MatchStatus.selesai => 'sudah-main',
        MatchStatus.semua => 'semua-partai',
      },
    };
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: 'turnamen-pcc-$slug.png')],
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Gambar gagal dibuat. Coba bagikan sebagai teks.')));
    }
  }
}

// --------------------------------------------------------------------- teks

String _formatInfo(League l) => [
  tourTypeLabel(l.type),
  if (l.type != TourType.gugur) l.format == 2 ? '2 set, 3 poin per set' : '1 set, 3 poin per set',
  if (l.hasKo) 'gugur ${koFormatLabel(l.koBestOf)}',
].join(' • ');

String _scoreLine(League l, TourMatchRef r) {
  final a = r.a == null ? 'Menunggu' : l.teamName(r.a), b = r.b == null ? 'Menunggu' : l.teamName(r.b);
  final o = l.outcomeOf(r);
  if (o == null) {
    return r.started ? '▫️ $a vs $b (berjalan: ${setsText(r.sets)})' : '▫️ $a vs $b';
  }
  if (o.wo) return '✅ ${o.winner == 'A' ? '*$a*' : a} vs ${o.winner == 'B' ? '*$b*' : b} (WO)';
  final sa = o.winner == 'A' ? '*$a*' : a, sb = o.winner == 'B' ? '*$b*' : b;
  return '✅ $sa ${o.setsA}–${o.setsB} $sb (${setsText(r.sets)})';
}

/// Teks WhatsApp.
String tourShareText(League l, TourShareItem item) {
  final b = StringBuffer()
    ..writeln('🏆 *${l.name.toUpperCase()}*')
    ..writeln(_formatInfo(l));
  switch (item) {
    case ShareStandings():
      b.writeln('📊 *KLASEMEN*');
      for (final sec in l.standings) {
        b.writeln();
        if (sec.title.isNotEmpty) b.writeln('*${sec.title}*');
        for (var i = 0; i < sec.rows.length; i++) {
          final r = sec.rows[i];
          final lolos = sec.advance > 0 && i < sec.advance ? ' ⭐' : '';
          b.writeln(
            '${i + 1}. ${r.name}$lolos — *${r.pts}* poin (main ${r.played}, set ${r.won}-${r.lost}, ${_signed(r.pointDiff)})',
          );
        }
      }
      b
        ..writeln()
        ..writeln('_3 poin per set yang dimenangkan_');
      if (l.standings.any((s) => s.advance > 0)) b.writeln('_⭐ lolos ke babak gugur_');
    case ShareDay(:final day):
      final date = l.dayDates[day];
      b.writeln('📅 *PEKAN $day*${date == null ? '' : ' • ${formatDayDate(date)}'}');
      final refs = l.allMatchRefs.where((r) => !r.isKo && r.day == day).toList();
      String? group;
      for (final r in refs) {
        final g = l.matches.firstWhere((m) => m.id == r.matchId).group;
        if (l.type == TourType.grup && g != group) {
          group = g;
          b
            ..writeln()
            ..writeln('*Grup $g*');
        }
        b.writeln(_scoreLine(l, r));
      }
    case ShareStatus(:final status):
      b.writeln(switch (status) {
        MatchStatus.belum => '⏳ *PARTAI BELUM MAIN / BELUM TUNTAS*',
        MatchStatus.selesai => '✅ *HASIL PARTAI*',
        MatchStatus.semua => '📋 *SEMUA PARTAI*',
      });
      for (final (title, refs) in statusSections(l, status)) {
        b
          ..writeln()
          ..writeln('*$title*');
        for (final r in refs) {
          final g = r.isKo || l.type != TourType.grup ? '' : ' (${r.label.split(' • ').first})';
          b.writeln('${_scoreLine(l, r)}$g');
        }
      }
    case ShareBracket():
      b.writeln('🧩 *BAGAN BABAK GUGUR*');
      final refs = l.allMatchRefs.where((r) => r.isKo).toList();
      String? label;
      for (final r in refs) {
        if (r.label != label) {
          label = r.label;
          b
            ..writeln()
            ..writeln('*${r.label}*');
        }
        b.writeln(_scoreLine(l, r));
      }
      final champ = l.champion;
      if (champ != null) {
        b
          ..writeln()
          ..writeln('🏆 *Juara: ${l.teamName(champ)}*');
      }
  }
  b
    ..writeln()
    ..write('_Skor PCC • pccdepok.my.id_');
  return b.toString();
}

String _signed(int n) => n > 0 ? '+$n' : '$n';

// ------------------------------------------------------------------- gambar

/// Gambar turnamen bergaya kartu Skor PCC: header gelap, isi krem, footer gelap.
class TourShareCard extends StatelessWidget {
  const TourShareCard({super.key, required this.league, required this.item, this.logo});
  final League league;
  final TourShareItem item;
  final ui.Image? logo;

  static const _w = 540.0;
  static const _header = 92.0, _title = 78.0, _footer = 44.0, _pad = 32.0;
  static const _row = 34.0, _sec = 40.0, _match = 58.0;

  List<TourMatchRef> get _dayRefs => switch (item) {
    ShareDay(:final day) => league.allMatchRefs.where((r) => !r.isKo && r.day == day).toList(),
    _ => const [],
  };

  List<TourMatchRef> get _koRefs => league.allMatchRefs.where((r) => r.isKo).toList();

  /// Tinggi menyesuaikan isi; minimal 4:5 supaya rapi di WhatsApp.
  Size get size {
    final body = switch (item) {
      ShareStandings() =>
        league.standings.fold<double>(0, (h, s) => h + (s.title.isEmpty ? 0 : _sec) + _row * (s.rows.length + 1) + 12) +
            30,
      ShareDay() =>
        _dayRefs.length * _match +
            (league.type == TourType.grup ? {for (final r in _dayRefs) _groupOf(r)}.length * _sec : 0),
      ShareStatus(:final status) => statusSections(
        league,
        status,
      ).fold<double>(0, (h, s) => h + _sec + s.$2.length * _match),
      ShareBracket() =>
        _koRefs.length * _match + {for (final r in _koRefs) r.label}.length * _sec + (league.champion == null ? 0 : 56),
    };
    final h = _header + _title + _footer + _pad + body;
    return Size(_w, h < 675 ? 675 : h);
  }

  String _groupOf(TourMatchRef r) => league.matches.firstWhere((m) => m.id == r.matchId).group;

  @override
  Widget build(BuildContext context) {
    final (title, sub) = switch (item) {
      ShareStandings() => ('KLASEMEN', _formatInfo(league)),
      ShareDay(:final day) => (
        'PEKAN $day',
        league.dayDates[day] == null ? _formatInfo(league) : formatDayDate(league.dayDates[day]!),
      ),
      ShareBracket() => ('BAGAN BABAK GUGUR', 'Babak gugur ${koFormatLabel(league.koBestOf)}'),
      ShareStatus(:final status) => switch (status) {
        MatchStatus.belum => ('BELUM MAIN', 'Partai belum dimainkan atau belum tuntas'),
        MatchStatus.selesai => ('HASIL', 'Partai yang sudah selesai'),
        MatchStatus.semua => ('SEMUA PARTAI', _formatInfo(league)),
      },
    };
    return SizedBox.fromSize(
      size: size,
      child: DefaultTextStyle(
        style: const TextStyle(fontFamily: 'PlusJakartaSans', color: Color(0xFF1C1A1A), fontSize: 15),
        child: ColoredBox(
          color: DxColors.pccCream,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _headerBar(),
              Container(
                height: _title,
                padding: const EdgeInsets.fromLTRB(22, 14, 22, 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(color: DxColors.pccRed, borderRadius: BorderRadius.circular(20)),
                          child: Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: DxColors.pccMuted, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      league.name.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w800,
                        fontSize: 26,
                        height: 1.05,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                  child: switch (item) {
                    ShareStandings() => _standings(),
                    ShareDay() => _matches(_dayRefs, groupHeaders: league.type == TourType.grup),
                    ShareBracket() => _bracket(),
                    ShareStatus(:final status) => _byStatus(status),
                  },
                ),
              ),
              _footerBar(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _headerBar() => Container(
    height: _header,
    color: DxColors.pccDark,
    padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
    child: Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            width: 56,
            height: 56,
            child: logo == null ? const ColoredBox(color: DxColors.pccRed) : RawImage(image: logo, fit: BoxFit.cover),
          ),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'TURNAMEN PCC',
                style: TextStyle(
                  fontFamily: kDisplayFont,
                  fontWeight: FontWeight.w800,
                  fontSize: 30,
                  color: Colors.white,
                  height: 1,
                ),
              ),
              SizedBox(height: 3),
              Text(
                'Pos Ceper Community • Sejak 2021',
                style: TextStyle(color: DxColors.pccGold, fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _footerBar() => Container(
    height: _footer,
    color: DxColors.pccDark,
    padding: const EdgeInsets.symmetric(horizontal: 22),
    child: Row(
      children: [
        Expanded(
          child: Text(
            item is ShareBracket || league.type == TourType.gugur
                ? 'Dicatat dengan Skor PCC'
                : '3 poin per set dimenangkan',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: DxColors.pccGold, fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ),
        const Text('pccdepok.my.id', style: TextStyle(color: Color(0xFFBDB6AE), fontSize: 13)),
      ],
    ),
  );

  Widget _secTitle(String s) => SizedBox(
    height: _sec,
    child: Align(
      alignment: Alignment.bottomLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          s.toUpperCase(),
          style: const TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w800, fontSize: 20),
        ),
      ),
    ),
  );

  Widget _standings() {
    const head = TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: .5);
    Widget c(String s, double w, {TextStyle? st, TextAlign al = TextAlign.center}) => SizedBox(
      width: w,
      child: Text(s, textAlign: al, maxLines: 1, overflow: TextOverflow.ellipsis, style: st),
    );
    Widget row(List<Widget> cells, {Color? bg, bool top = false}) => Container(
      height: _row,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        border: top ? null : const Border(top: BorderSide(color: DxColors.pccLine)),
      ),
      child: Row(children: cells),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final sec in league.standings) ...[
          if (sec.title.isNotEmpty) _secTitle(sec.title),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: ColoredBox(
              color: Colors.white,
              child: Column(
                children: [
                  row(
                    [
                      c('#', 26, st: head),
                      Expanded(child: Text('PASANGAN', style: head)),
                      c('MAIN', 44, st: head),
                      c('M', 34, st: head),
                      c('K', 34, st: head),
                      c('+/-', 50, st: head),
                      c('POIN', 50, st: head),
                    ],
                    bg: DxColors.pccDark,
                    top: true,
                  ),
                  for (var i = 0; i < sec.rows.length; i++)
                    row([
                      c(
                        '${i + 1}',
                        26,
                        st: const TextStyle(color: DxColors.pccMuted, fontWeight: FontWeight.w700),
                      ),
                      Expanded(
                        child: Text(
                          sec.rows[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      c('${sec.rows[i].played}', 44),
                      c('${sec.rows[i].won}', 34),
                      c('${sec.rows[i].lost}', 34),
                      c(
                        _signed(sec.rows[i].pointDiff),
                        50,
                        st: const TextStyle(color: DxColors.pccMuted, fontSize: 13),
                      ),
                      c(
                        '${sec.rows[i].pts}',
                        50,
                        st: const TextStyle(
                          fontFamily: kDisplayFont,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                          color: DxColors.pccRed,
                        ),
                      ),
                    ], bg: sec.advance > 0 && i < sec.advance ? DxColors.pccGold.withValues(alpha: .18) : null),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
        Text(
          'M/K = set menang/kalah${league.standings.any((s) => s.advance > 0) ? ' • baris emas = lolos' : ''}',
          style: const TextStyle(color: DxColors.pccMuted, fontSize: 12),
        ),
      ],
    );
  }

  Widget _matchRow(TourMatchRef r) {
    final o = league.outcomeOf(r);
    final a = r.a == null ? 'Menunggu' : league.teamName(r.a);
    final b = r.b == null ? 'Menunggu' : league.teamName(r.b);
    Widget side(String n, Color c, String? score, bool win, {bool right = false}) => Expanded(
      child: Row(
        mainAxisAlignment: right ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!right) Container(width: 5, height: 26, color: c),
          if (!right) const SizedBox(width: 8),
          Flexible(
            child: Text(
              n,
              maxLines: 2,
              textAlign: right ? TextAlign.right : TextAlign.left,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: win ? FontWeight.w800 : FontWeight.w600,
                color: r.a == null && r.b == null ? DxColors.pccMuted : null,
                height: 1.1,
              ),
            ),
          ),
          if (right) const SizedBox(width: 8),
          if (right) Container(width: 5, height: 26, color: c),
        ],
      ),
    );
    final mid = o == null
        ? (r.started ? setsText(r.sets) : 'vs')
        : o.wo
        ? 'WO'
        : '${o.setsA} – ${o.setsB}';
    final detail = o != null ? (o.wo ? '' : setsText(r.sets)) : (r.started ? 'belum tuntas' : 'belum main');
    return Container(
      height: _match - 6,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: DxColors.pccLine),
      ),
      child: Row(
        children: [
          side(a, DxColors.pccRed, null, o?.winner == 'A'),
          SizedBox(
            width: 110,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  mid,
                  style: TextStyle(
                    fontFamily: kDisplayFont,
                    fontWeight: FontWeight.w800,
                    fontSize: o == null ? 16 : 22,
                    color: o == null ? DxColors.pccMuted : DxColors.pccDark,
                    height: 1,
                  ),
                ),
                if (detail.isNotEmpty)
                  Text(detail, maxLines: 1, style: const TextStyle(color: DxColors.pccMuted, fontSize: 10)),
              ],
            ),
          ),
          side(b, DxColors.pccBlue, null, o?.winner == 'B', right: true),
        ],
      ),
    );
  }

  Widget _matches(List<TourMatchRef> refs, {bool groupHeaders = false}) {
    final children = <Widget>[];
    String? g;
    for (final r in refs) {
      if (groupHeaders && _groupOf(r) != g) {
        g = _groupOf(r);
        children.add(_secTitle('Grup $g'));
      }
      children.add(_matchRow(r));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }

  Widget _byStatus(MatchStatus status) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (title, refs) in statusSections(league, status)) ...[
        _secTitle(title),
        for (final r in refs) _matchRow(r),
      ],
    ],
  );

  Widget _bracket() {
    final children = <Widget>[];
    String? label;
    for (final r in _koRefs) {
      if (r.label != label) {
        label = r.label;
        children.add(_secTitle(r.label));
      }
      children.add(_matchRow(r));
    }
    final champ = league.champion;
    if (champ != null) {
      children.add(
        Container(
          height: 48,
          margin: const EdgeInsets.only(top: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(color: DxColors.pccDark, borderRadius: BorderRadius.circular(10)),
          child: Text(
            '🏆  JUARA: ${league.teamName(champ).toUpperCase()}',
            style: const TextStyle(
              fontFamily: kDisplayFont,
              color: DxColors.pccGold,
              fontWeight: FontWeight.w800,
              fontSize: 22,
            ),
          ),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
  }
}
