import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// Tulisan "SKOR PCC" dengan PCC emas.
class PccWordmark extends StatelessWidget {
  const PccWordmark({super.key, this.size = 22, this.color = Colors.white});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w800,
      letterSpacing: size * 0.08,
      color: color,
      height: 1,
    );
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: 'SKOR ', style: style),
          TextSpan(
            text: 'PCC',
            style: style.copyWith(color: DxColors.gold),
          ),
        ],
      ),
      semanticsLabel: 'Skor PCC',
    );
  }
}

/// Header hitam Skor PCC: logo, "SKOR PCC", dan "Pos Ceper Community • Sejak 2021".
class PccHeader extends StatelessWidget {
  const PccHeader({super.key, this.trailing});
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DxColors.pccDark,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 16),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.asset('assets/brand/icon-app.png', width: 52, height: 52),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SKOR PCC',
                      style: TextStyle(
                        fontFamily: kDisplayFont,
                        fontWeight: FontWeight.w800,
                        fontSize: 28,
                        color: Colors.white,
                        height: 1,
                        letterSpacing: .5,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'Pos Ceper Community • Sejak 2021',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: DxColors.pccGold, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
