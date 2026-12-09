import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../rules/rules.dart';

/// Batu domino balak (kedua sisi sama), titik digambar sesuai angka 0 sampai 6.
class BalakStone extends StatelessWidget {
  const BalakStone({super.key, required this.value, this.width = 56});
  final int value;
  final double width;

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    return Semantics(
      label: 'Batu balak $value',
      child: Container(
        width: width,
        height: width * 1.9,
        padding: EdgeInsets.all(width * 0.1),
        decoration: BoxDecoration(
          color: t.tileBg,
          borderRadius: BorderRadius.circular(width * 0.16),
          border: Border.all(color: t.tileEdge, width: width * 0.05),
        ),
        child: Column(
          children: [
            Expanded(child: _Pips(value, t.pipTop)),
            Container(
              height: width * 0.05,
              color: t.tileEdge,
              margin: EdgeInsets.symmetric(vertical: width * 0.04),
            ),
            Expanded(child: _Pips(value, t.pipBottom)),
          ],
        ),
      ),
    );
  }
}

class _Pips extends StatelessWidget {
  const _Pips(this.n, this.color);
  final int n;
  final Color color;

  // Posisi titik di kotak 3x3 untuk angka 0 sampai 6.
  static const _layout = <int, List<int>>{
    0: [],
    1: [4],
    2: [0, 8],
    3: [0, 4, 8],
    4: [0, 2, 6, 8],
    5: [0, 2, 4, 6, 8],
    6: [0, 2, 3, 5, 6, 8],
  };

  @override
  Widget build(BuildContext context) {
    final on = _layout[n]!.toSet();
    return GridView.count(
      crossAxisCount: 3,
      physics: const NeverScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        for (var i = 0; i < 9; i++)
          Center(
            child: on.contains(i)
                ? FractionallySizedBox(
                    widthFactor: 0.72,
                    heightFactor: 0.72,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
      ],
    );
  }
}

/// Panel skor gaya Duel: nama, strip set, angka besar, garis kemajuan.
/// Ketuk panel untuk input poin; ketuk nama untuk mengganti nama.
class DuelPanel extends StatelessWidget {
  const DuelPanel({
    super.key,
    required this.team,
    required this.name,
    required this.score,
    required this.footer,
    required this.progress,
    required this.isSetWinner,
    required this.onTap,
    required this.onNameTap,
    this.big = false,
  });

  final Team team;
  final String name;
  final TeamScore score;
  final String footer;

  /// 0..1 menuju target, atau null bila tidak ada target.
  final double? progress;
  final bool isSetWinner;
  final VoidCallback onTap;
  final VoidCallback onNameTap;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final isA = team == Team.a;
    final base = isA ? t.nameBarA : t.nameBarB;
    final grad = t.panelGradient;
    final fg = grad ? Colors.white : (isA ? t.cardScoreA : t.cardScoreB);
    final soft = grad ? Colors.white.withValues(alpha: .78) : t.cardMuted;
    final bg = grad ? null : (isA ? t.cardA : t.cardB);
    final align = isA ? CrossAxisAlignment.start : CrossAxisAlignment.end;
    final strips = score.sets < 3 ? 3 : score.sets + 1;
    final radius = BorderRadius.circular(28);
    return Semantics(
      button: true,
      label: '$name, ${score.points} poin, ${score.sets} set. Ketuk untuk input poin.',
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        child: Ink(
          decoration: BoxDecoration(
            color: bg,
            borderRadius: radius,
            gradient: grad
                ? LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [base, Color.lerp(base, Colors.black, .45)!, Color.lerp(base, Colors.black, .7)!],
                    stops: const [0, .7, 1],
                  )
                : null,
            border: Border.all(
              color: isSetWinner ? t.accent : (grad ? Colors.transparent : base.withValues(alpha: .6)),
              width: isSetWinner ? 3 : 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: base.withValues(alpha: grad ? .35 : .15),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
              child: Column(
                crossAxisAlignment: align,
                children: [
                  InkWell(
                    onTap: onNameTap,
                    borderRadius: BorderRadius.circular(8),
                    child: Column(
                      crossAxisAlignment: align,
                      children: [
                        Text(
                          isA ? 'PASANGAN A' : 'PASANGAN B',
                          style: TextStyle(color: soft, fontSize: 11, letterSpacing: 1.5, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: grad ? Colors.white : fg, fontWeight: FontWeight.w800, fontSize: 16),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var i = 0; i < strips; i++)
                        Container(
                          width: 20,
                          height: 6,
                          margin: EdgeInsets.only(left: isA || i == 0 ? 0 : 5, right: isA ? 5 : 0),
                          decoration: BoxDecoration(
                            color: i < score.sets ? t.accent : fg.withValues(alpha: .22),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ],
                  ),
                  Expanded(
                    child: Align(
                      alignment: isA ? Alignment.bottomLeft : Alignment.bottomRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${score.points}',
                          style: TextStyle(
                            fontFamily: kDisplayFont,
                            fontSize: big ? 190 : 140,
                            fontWeight: FontWeight.w800,
                            color: fg,
                            height: 1,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (progress != null) ...[
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 8,
                        child: Stack(
                          children: [
                            Positioned.fill(child: ColoredBox(color: fg.withValues(alpha: .18))),
                            Align(
                              alignment: isA ? Alignment.centerLeft : Alignment.centerRight,
                              child: FractionallySizedBox(
                                widthFactor: progress!.clamp(0, 1).toDouble(),
                                heightFactor: 1,
                                child: ColoredBox(color: grad ? Colors.white : fg),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    isSetWinner ? 'Menang set!' : footer,
                    style: TextStyle(color: isSetWinner ? t.accent : soft, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Medali di tengah: batu balak yang sedang jalan, atau nomor gocokan.
class BalakMedal extends StatelessWidget {
  const BalakMedal({super.key, required this.usesBalak, required this.balak, required this.round});
  final bool usesBalak;
  final int balak;
  final int round;

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    return Semantics(
      container: true,
      label: usesBalak ? 'Balak $balak' : 'Gocokan $round',
      child: ExcludeSemantics(child: _medal(t)),
    );
  }

  Widget _medal(DxTheme t) {
    return Container(
      width: 76,
      padding: const EdgeInsets.fromLTRB(0, 10, 0, 8),
      decoration: BoxDecoration(
        color: t.dark ? const Color(0xFF140D10) : t.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: t.accent, width: 2),
        boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 20, offset: Offset(0, 8))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (usesBalak)
            BalakStone(value: balak, width: 30)
          else
            Text(
              '$round',
              style: TextStyle(color: t.accent, fontSize: 34, fontWeight: FontWeight.w900, height: 1),
            ),
          const SizedBox(height: 6),
          Text(
            usesBalak ? 'BALAK $balak' : 'GOCOKAN',
            style: TextStyle(color: t.accentText, fontWeight: FontWeight.w800, fontSize: 11, letterSpacing: 1),
          ),
        ],
      ),
    );
  }
}

/// Satu tombol di dok aksi bawah.
class DockButton extends StatelessWidget {
  const DockButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
    this.flex = 1,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final int flex;

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final filled = color != null;
    final fg = filled ? Colors.white : t.text;
    return Expanded(
      flex: flex,
      child: Material(
        color: color ?? Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onPressed,
          child: SizedBox(
            height: 58,
            child: Opacity(
              opacity: onPressed == null ? .4 : 1,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: fg, size: 22),
                  const SizedBox(height: 3),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: fg, fontSize: 11, fontWeight: filled ? FontWeight.w800 : FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
