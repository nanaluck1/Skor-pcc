import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/theme.dart';
import '../../rules/rules.dart';

/// Ukuran gambar share (logis). Disimpan 2x: 1080 × 1350, pas untuk WhatsApp.
const shareCardSize = Size(540, 675);

enum ShareKind { image, text }

/// Bagikan rekap pertandingan. Pencatat memilih dulu: gambar papan skor atau teks rekap.
Future<void> shareMatch(
  BuildContext context, {
  required MatchState state,
  required RuleSet rules,
  required TeamNames names,
  DateTime? date,
}) async {
  final kind = await showModalBottomSheet<ShareKind>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text('Bagikan skor sebagai', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          ),
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: const Text('Gambar'),
            subtitle: const Text('Papan skor PCC dan rincian tiap set'),
            onTap: () => Navigator.pop(ctx, ShareKind.image),
          ),
          ListTile(
            leading: const Icon(Icons.notes),
            title: const Text('Teks'),
            subtitle: const Text('Rekap lengkap, termasuk pelanggaran'),
            onTap: () => Navigator.pop(ctx, ShareKind.text),
          ),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  if (kind == null || !context.mounted) return;
  final d = date ?? DateTime.now();
  if (kind == ShareKind.text) {
    await SharePlus.instance.share(ShareParams(text: shareText(state, rules, names, date: d)));
    return;
  }
  final t = context.dx;
  final view = View.of(context);
  try {
    final logo = await loadShareLogo();
    final png = await renderWidgetToPng(
      ShareCard(state: state, rules: rules, names: names, date: d, logo: logo, colorA: t.nameBarA, colorB: t.nameBarB),
      view: view,
      size: shareCardSize,
      pixelRatio: 2,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(png, mimeType: 'image/png', name: 'skor-pcc.png')],
      ),
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Gambar gagal dibuat. Coba bagikan sebagai teks.')));
    }
  }
}

Future<ui.Image> loadShareLogo() async {
  final data = await rootBundle.load('assets/brand/icon-app.png');
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 160);
  return (await codec.getNextFrame()).image;
}

/// Gambar [widget] di luar layar dan kembalikan PNG-nya.
Future<Uint8List> renderWidgetToPng(
  Widget widget, {
  required ui.FlutterView view,
  required Size size,
  double pixelRatio = 2,
}) async {
  final boundary = RenderRepaintBoundary();
  final renderView = RenderView(
    view: view,
    child: RenderPositionedBox(alignment: Alignment.center, child: boundary),
    configuration: ViewConfiguration(
      logicalConstraints: BoxConstraints.tight(size),
      physicalConstraints: BoxConstraints.tight(size * pixelRatio),
      devicePixelRatio: 1,
    ),
  );
  final pipelineOwner = PipelineOwner()..rootNode = renderView;
  renderView.prepareInitialFrame();
  final buildOwner = BuildOwner(focusManager: FocusManager());
  final root = RenderObjectToWidgetAdapter<RenderBox>(
    container: boundary,
    child: MediaQuery(
      data: MediaQueryData(size: size),
      child: Directionality(textDirection: TextDirection.ltr, child: widget),
    ),
  ).attachToRenderTree(buildOwner);
  buildOwner
    ..buildScope(root)
    ..finalizeTree();
  pipelineOwner
    ..flushLayout()
    ..flushCompositingBits()
    ..flushPaint();
  final image = await boundary.toImage(pixelRatio: pixelRatio);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// Desain A "Papan Skor": header PCC, kartu set merah/biru, dan rincian tiap set.
class ShareCard extends StatelessWidget {
  const ShareCard({
    super.key,
    required this.state,
    required this.rules,
    required this.names,
    required this.date,
    this.logo,
    this.colorA = DxColors.pccRed,
    this.colorB = DxColors.pccBlue,
  });

  final MatchState state;
  final RuleSet rules;
  final TeamNames names;
  final DateTime date;
  final ui.Image? logo;
  final Color colorA, colorB;

  /// Baris rincian yang muat di gambar; set lama di atasnya diringkas.
  static const maxRows = 7;

  Color _color(Team t) => t == Team.a ? colorA : colorB;

  @override
  Widget build(BuildContext context) {
    final s = state;
    final sa = s.teamA.sets, sb = s.teamB.sets;
    final running = s.hasRunningSet;
    final leader = sa == sb ? null : (sa > sb ? Team.a : Team.b);
    final badge = leader == null ? null : (running ? 'UNGGUL' : 'MENANG');

    final rows = <_Row>[
      for (var i = 0; i < s.setRecap.length; i++)
        _Row('Set ${i + 1}', s.setRecap[i].pointsA, s.setRecap[i].pointsB, s.setRecap[i].winner),
      if (running || s.setRecap.isEmpty) _Row('Set ${s.setRecap.length + 1}', s.teamA.points, s.teamB.points, null),
    ];
    final hidden = rows.length > maxRows ? rows.length - maxRows : 0;
    final shown = rows.sublist(hidden);

    return SizedBox.fromSize(
      size: shareCardSize,
      child: DefaultTextStyle(
        style: const TextStyle(fontFamily: 'PlusJakartaSans', color: Color(0xFF1C1A1A), fontSize: 15),
        child: ColoredBox(
          color: DxColors.pccCream,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        formatDayDate(date),
                        style: const TextStyle(color: DxColors.pccMuted, fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(child: _teamCard(Team.a, sa, leader == Team.a ? badge : null)),
                          const SizedBox(width: 12),
                          Expanded(child: _teamCard(Team.b, sb, leader == Team.b ? badge : null)),
                        ],
                      ),
                      const SizedBox(height: 14),
                      _table(shown, hidden),
                    ],
                  ),
                ),
              ),
              Container(
                color: DxColors.pccDark,
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                child: const Row(
                  children: [
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: 'Dicatat dengan '),
                          TextSpan(
                            text: 'Skor PCC',
                            style: TextStyle(color: DxColors.pccGold, fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                      style: TextStyle(color: Color(0xFFBDB6AE), fontSize: 13),
                    ),
                    Spacer(),
                    Text('pccdepok.my.id', style: TextStyle(color: Color(0xFFBDB6AE), fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() => Container(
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
            children: [
              Text(
                'SKOR PCC',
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
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
          decoration: BoxDecoration(color: DxColors.pccGold, borderRadius: BorderRadius.circular(999)),
          child: Text(
            rules.targetLabel.toUpperCase(),
            style: const TextStyle(
              fontFamily: kDisplayFont,
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: DxColors.pccDark,
            ),
          ),
        ),
      ],
    ),
  );

  Widget _teamCard(Team team, int sets, String? badge) {
    final c = _color(team);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: badge != null ? c : c.withValues(alpha: .3), width: badge != null ? 3 : 2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: c,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    names.of(team),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                if (badge != null)
                  Container(
                    margin: const EdgeInsets.only(left: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(color: DxColors.pccGold, borderRadius: BorderRadius.circular(999)),
                    child: Text(
                      badge,
                      style: const TextStyle(color: DxColors.pccDark, fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'SET',
            style: TextStyle(fontSize: 12, letterSpacing: 2, fontWeight: FontWeight.w700, color: DxColors.pccMuted),
          ),
          Text(
            '$sets',
            style: TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w800, fontSize: 110, height: 1, color: c),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _table(List<_Row> rows, int hidden) {
    Widget pts(int v, bool won, Team t) => Text(
      '$v',
      style: TextStyle(fontWeight: won ? FontWeight.w800 : FontWeight.w600, color: won ? _color(t) : null),
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DxColors.pccLine),
      ),
      child: Column(
        children: [
          if (hidden > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                '$hidden set sebelumnya tidak ditampilkan',
                style: const TextStyle(color: DxColors.pccMuted, fontSize: 13),
              ),
            ),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(r.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        pts(r.a, r.winner == Team.a, Team.a),
                        const Text('  –  '),
                        pts(r.b, r.winner == Team.b, Team.b),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Text(
                      r.winner == null ? 'berjalan' : names.of(r.winner!),
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontStyle: r.winner == null ? FontStyle.italic : null,
                        color: r.winner == null ? DxColors.pccMuted : _color(r.winner!),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Row {
  const _Row(this.label, this.a, this.b, this.winner);
  final String label;
  final int a, b;
  final Team? winner;
}
