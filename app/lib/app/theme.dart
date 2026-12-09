import 'package:material_ui/material_ui.dart';

/// Warna merek Skor PCC (merah dan emas logo PCC).
abstract final class DxColors {
  /// Warna web Skor PCC.
  static const pccDark = Color(0xFF141416);
  static const pccCream = Color(0xFFF5F0E8);
  static const pccGold = Color(0xFFF2B705);
  static const pccRed = Color(0xFFC1121F);
  static const pccBlue = Color(0xFF1D4ED8);
  static const pccLine = Color(0xFFE4DCCF);
  static const pccMuted = Color(0xFF6B635C);
  static const waGreen = Color(0xFF0F8A5F);

  static const red = Color(0xFF861B25);
  static const redDark = Color(0xFF5E0F18);
  static const gold = Color(0xFFE8B84A);
  static const goldSoft = Color(0xFFF3D48A);
  static const ink = Color(0xFF30262A);
  static const muted = Color(0xFF7D6F64);
  static const line = Color(0xFFE7D6B4);
  static const bg = Color(0xFFF7F0E3);
  static const card = Color(0xFFFFFDF8);

  /// Warna meja: pasangan A merah, pasangan B biru.
  static const teamA = Color(0xFFC1121F);
  static const teamB = Color(0xFF1D4ED8);
}

/// Satu tema tampilan. Dipasang sebagai ThemeExtension, dibaca lewat `context.dx`.
@immutable
class DxTheme extends ThemeExtension<DxTheme> {
  const DxTheme({
    required this.id,
    required this.label,
    required this.dark,
    required this.bg,
    required this.surface,
    required this.text,
    required this.muted,
    required this.line,
    required this.bar,
    required this.onBar,
    required this.accent,
    required this.onAccent,
    required this.primary,
    required this.onPrimary,
    required this.teamA,
    required this.teamB,
    required this.nameBarA,
    required this.nameBarB,
    required this.cardA,
    required this.cardB,
    required this.cardScoreA,
    required this.cardScoreB,
    required this.cardMuted,
    required this.glow,
    required this.statusFrom,
    required this.statusTo,
    required this.homeFrom,
    required this.homeTo,
    required this.tileBg,
    required this.tileEdge,
    required this.pipTop,
    required this.pipBottom,
    this.panelGradient = true,
    this.homeGlow,
  });

  /// Panel skor memakai gradasi warna pasangan (teks putih). false = kartu
  /// polos [cardA]/[cardB] dengan angka berwarna.
  final bool panelGradient;

  /// Cahaya di atas beranda/papan skor (gradasi radial). null = tanpa cahaya.
  final Color? homeGlow;

  final String id;
  final String label;

  /// Latar gelap (teks terang).
  final bool dark;
  final Color bg, surface, text, muted, line;
  final Color bar, onBar, accent, onAccent, primary, onPrimary;

  /// Warna pasangan di atas latar/kartu biasa.
  final Color teamA, teamB;

  /// Kartu skor pasangan.
  final Color nameBarA, nameBarB, cardA, cardB, cardScoreA, cardScoreB, cardMuted;
  final bool glow;
  final Color statusFrom, statusTo, homeFrom, homeTo;
  final Color tileBg, tileEdge, pipTop, pipBottom;

  Color team(bool isA) => isA ? teamA : teamB;

  /// Warna aksen untuk teks kecil: emas di latar gelap, cokelat emas di latar terang.
  Color get accentText => dark ? accent : const Color(0xFF8A5A00);

  /// Tema bawaan Skor PCC: krem, header hitam, merah-emas, seperti web Skor PCC.
  static const pcc = DxTheme(
    id: 'pcc',
    label: 'PCC',
    dark: false,
    bg: DxColors.pccCream,
    surface: Colors.white,
    text: Color(0xFF1C1A1A),
    muted: DxColors.pccMuted,
    line: DxColors.pccLine,
    bar: DxColors.pccDark,
    onBar: Colors.white,
    accent: DxColors.pccGold,
    onAccent: DxColors.pccDark,
    primary: DxColors.pccRed,
    onPrimary: Colors.white,
    teamA: DxColors.pccRed,
    teamB: DxColors.pccBlue,
    nameBarA: DxColors.pccRed,
    nameBarB: DxColors.pccBlue,
    cardA: Colors.white,
    cardB: Colors.white,
    cardScoreA: DxColors.pccRed,
    cardScoreB: DxColors.pccBlue,
    cardMuted: DxColors.pccMuted,
    glow: false,
    statusFrom: DxColors.pccDark,
    statusTo: Color(0xFF4A0E15),
    homeFrom: DxColors.pccDark,
    homeTo: DxColors.pccDark,
    tileBg: Color(0xFFFFFDF6),
    tileEdge: DxColors.pccGold,
    pipTop: DxColors.pccRed,
    pipBottom: DxColors.pccRed,
    panelGradient: false,
  );

  static const klasik = DxTheme(
    id: 'klasik',
    label: 'Klasik',
    dark: false,
    bg: DxColors.bg,
    surface: DxColors.card,
    text: DxColors.ink,
    muted: DxColors.muted,
    line: DxColors.line,
    bar: DxColors.red,
    onBar: Colors.white,
    accent: DxColors.gold,
    onAccent: DxColors.ink,
    primary: DxColors.red,
    onPrimary: Colors.white,
    teamA: DxColors.teamA,
    teamB: DxColors.teamB,
    nameBarA: DxColors.teamA,
    nameBarB: DxColors.teamB,
    cardA: DxColors.card,
    cardB: DxColors.card,
    cardScoreA: DxColors.teamA,
    cardScoreB: DxColors.teamB,
    cardMuted: DxColors.redDark,
    glow: false,
    statusFrom: DxColors.ink,
    statusTo: DxColors.redDark,
    homeFrom: DxColors.red,
    homeTo: DxColors.redDark,
    tileBg: Color(0xFFFAF4E4),
    tileEdge: DxColors.gold,
    pipTop: DxColors.ink,
    pipBottom: DxColors.teamA,
  );

  static const arena = DxTheme(
    id: 'arena',
    label: 'Arena',
    dark: true,
    bg: Color(0xFF120A0D),
    surface: Color(0xFF1F1216),
    text: Color(0xFFF5EEE6),
    muted: Color(0xFFB9AAA2),
    line: Color(0xFF3A2429),
    bar: Color(0xFF1A0F13),
    onBar: Colors.white,
    accent: DxColors.gold,
    onAccent: Color(0xFF1E1414),
    primary: DxColors.gold,
    onPrimary: Color(0xFF1E1414),
    teamA: Color(0xFFFF5A6B),
    teamB: Color(0xFF6E97FF),
    nameBarA: Color(0xFFB01A2B),
    nameBarB: Color(0xFF2747B8),
    cardA: Color(0xFF2A0C12),
    cardB: Color(0xFF0D1633),
    cardScoreA: Color(0xFFFF5A6B),
    cardScoreB: Color(0xFF6E97FF),
    cardMuted: Color(0xFFE8B84A),
    glow: true,
    statusFrom: Color(0xFF2A1418),
    statusTo: Color(0xFF1A0F13),
    homeFrom: Color(0xFF2A1418),
    homeTo: Color(0xFF120A0D),
    tileBg: Color(0xFFFAF4E4),
    tileEdge: DxColors.gold,
    pipTop: Color(0xFF1E1414),
    pipBottom: Color(0xFFB21826),
  );

  static const mejaHijau = DxTheme(
    id: 'hijau',
    panelGradient: false,
    label: 'Meja Hijau',
    dark: true,
    bg: Color(0xFF0E3B2C),
    surface: Color(0xFF134A37),
    text: Color(0xFFF3F7EF),
    muted: Color(0xFFBFD6C8),
    line: Color(0xFF1F5A45),
    bar: Color(0xFF5A3A22),
    onBar: Color(0xFFFFF6E2),
    accent: Color(0xFFF2C14E),
    onAccent: Color(0xFF2A1C0E),
    primary: Color(0xFFF2C14E),
    onPrimary: Color(0xFF2A1C0E),
    teamA: Color(0xFFFF8A94),
    teamB: Color(0xFF9DB8FF),
    nameBarA: Color(0xFFB21826),
    nameBarB: Color(0xFF1D4ED8),
    cardA: Color(0xFFFAF4E4),
    cardB: Color(0xFFFAF4E4),
    cardScoreA: Color(0xFFB21826),
    cardScoreB: Color(0xFF1D4ED8),
    cardMuted: Color(0xFF5B4A3A),
    glow: false,
    statusFrom: Color(0xFF0B3125),
    statusTo: Color(0xFF0B3125),
    homeFrom: Color(0xFF14523D),
    homeTo: Color(0xFF0B3125),
    tileBg: Color(0xFFFAF4E4),
    tileEdge: Color(0xFF8A5A2E),
    pipTop: Color(0xFF1E1414),
    pipBottom: Color(0xFFB21826),
  );

  static const malam = DxTheme(
    id: 'malam',
    panelGradient: false,
    label: 'Malam',
    dark: true,
    bg: Color(0xFF000000),
    surface: Color(0xFF111111),
    text: Color(0xFFEDEDED),
    muted: Color(0xFFA3A3A3),
    line: Color(0xFF262626),
    bar: Color(0xFF000000),
    onBar: Color(0xFFEDEDED),
    accent: DxColors.gold,
    onAccent: Color(0xFF141414),
    primary: DxColors.gold,
    onPrimary: Color(0xFF141414),
    teamA: Color(0xFFF0505F),
    teamB: Color(0xFF5B8CFF),
    nameBarA: Color(0xFF8E1F2A),
    nameBarB: Color(0xFF233F8F),
    cardA: Color(0xFF111111),
    cardB: Color(0xFF111111),
    cardScoreA: Color(0xFFF0505F),
    cardScoreB: Color(0xFF5B8CFF),
    cardMuted: DxColors.gold,
    glow: false,
    statusFrom: Color(0xFF111111),
    statusTo: Color(0xFF111111),
    homeFrom: Color(0xFF111111),
    homeTo: Color(0xFF000000),
    tileBg: Color(0xFF1C1C1C),
    tileEdge: DxColors.gold,
    pipTop: DxColors.gold,
    pipBottom: Color(0xFFF0505F),
  );

  static const duel = DxTheme(
    id: 'duel',
    label: 'Duel',
    dark: true,
    bg: Color(0xFF0E090B),
    surface: Color(0xFF1A1013),
    text: Color(0xFFF5EEE6),
    muted: Color(0xFFA8988F),
    line: Color(0xFF2E1E23),
    bar: Color(0xFF0E090B),
    onBar: Color(0xFFF5EEE6),
    accent: DxColors.gold,
    onAccent: Color(0xFF1E1414),
    primary: DxColors.gold,
    onPrimary: Color(0xFF1E1414),
    teamA: Color(0xFFFF6B7B),
    teamB: Color(0xFF7FA3FF),
    nameBarA: Color(0xFFC0172B),
    nameBarB: Color(0xFF2456E6),
    cardA: Color(0xFFC0172B),
    cardB: Color(0xFF2456E6),
    cardScoreA: Colors.white,
    cardScoreB: Colors.white,
    cardMuted: Color(0xFFFFE3A3),
    glow: false,
    statusFrom: Color(0xFF1A1013),
    statusTo: Color(0xFF1A1013),
    homeFrom: Color(0xFF3A121A),
    homeTo: Color(0xFF0E090B),
    tileBg: Color(0xFFFAF4E4),
    tileEdge: DxColors.gold,
    pipTop: Color(0xFF1E1414),
    pipBottom: Color(0xFFB21826),
    homeGlow: Color(0xFF2B1117),
  );

  static const all = [pcc, duel, klasik, arena, mejaHijau, malam];

  static DxTheme byId(String? id) => all.firstWhere((t) => t.id == id, orElse: () => pcc);

  DxTheme _withTeamColors({
    Color? teamA,
    Color? teamB,
    Color? nameBarA,
    Color? nameBarB,
    Color? cardA,
    Color? cardB,
    Color? cardScoreA,
    Color? cardScoreB,
  }) => DxTheme(
    id: id,
    label: label,
    dark: dark,
    bg: bg,
    surface: surface,
    text: text,
    muted: muted,
    line: line,
    bar: bar,
    onBar: onBar,
    accent: accent,
    onAccent: onAccent,
    primary: primary,
    onPrimary: onPrimary,
    teamA: teamA ?? this.teamA,
    teamB: teamB ?? this.teamB,
    nameBarA: nameBarA ?? this.nameBarA,
    nameBarB: nameBarB ?? this.nameBarB,
    cardA: cardA ?? this.cardA,
    cardB: cardB ?? this.cardB,
    cardScoreA: cardScoreA ?? this.cardScoreA,
    cardScoreB: cardScoreB ?? this.cardScoreB,
    cardMuted: cardMuted,
    glow: glow,
    statusFrom: statusFrom,
    statusTo: statusTo,
    homeFrom: homeFrom,
    homeTo: homeTo,
    tileBg: tileBg,
    tileEdge: tileEdge,
    pipTop: pipTop,
    pipBottom: pipBottom,
    panelGradient: panelGradient,
    homeGlow: homeGlow,
  );

  /// Tema ini dengan warna pasangan dari [p]. Merah–Biru = tema apa adanya.
  DxTheme withTeams(TeamPalette p) {
    if (p.id == TeamPalette.merahBiru.id) return this;
    Color text(TeamColor c) => dark ? c.bright : c.deep;
    Color card(TeamColor c, Color old) => switch (id) {
      'duel' => c.strong,
      'arena' => c.tint,
      _ => old,
    };
    Color score(TeamColor c, Color old) => switch (id) {
      'duel' => old,
      'klasik' || 'hijau' || 'pcc' => c.deep,
      _ => c.bright,
    };
    return _withTeamColors(
      teamA: text(p.a),
      teamB: text(p.b),
      nameBarA: p.a.strong,
      nameBarB: p.b.strong,
      cardA: card(p.a, cardA),
      cardB: card(p.b, cardB),
      cardScoreA: score(p.a, cardScoreA),
      cardScoreB: score(p.b, cardScoreB),
    );
  }

  @override
  DxTheme copyWith() => this;

  @override
  DxTheme lerp(DxTheme? other, double t) => other == null || t < .5 ? this : other;
}

extension DxThemeContext on BuildContext {
  DxTheme get dx => Theme.of(this).extension<DxTheme>() ?? DxTheme.pcc;
}

/// Tema yang sedang dipakai. Mengganti nilainya langsung mengubah tampilan.
final themeNotifier = ValueNotifier<DxTheme>(DxTheme.pcc);

/// Huruf angka dan judul, sama dengan web Skor PCC.
const kDisplayFont = 'BarlowCondensed';

ThemeData buildTheme([DxTheme t = DxTheme.pcc]) {
  final scheme = ColorScheme.fromSeed(
    seedColor: DxColors.red,
    brightness: t.dark ? Brightness.dark : Brightness.light,
    primary: t.primary,
    onPrimary: t.onPrimary,
    secondary: t.accent,
    onSecondary: t.onAccent,
    surface: t.surface,
    onSurface: t.text,
    outline: t.line,
    secondaryContainer: t.dark ? Color.alphaBlend(t.accent.withValues(alpha: .16), t.surface) : null,
    onSecondaryContainer: t.dark ? t.text : null,
  );
  return ThemeData(
    colorScheme: scheme,
    fontFamily: 'PlusJakartaSans',
    extensions: [t],
    scaffoldBackgroundColor: t.bg,
    cardTheme: CardThemeData(color: t.surface, surfaceTintColor: Colors.transparent),
    dialogTheme: DialogThemeData(backgroundColor: t.surface),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: t.bg),
    appBarTheme: AppBarTheme(backgroundColor: t.bar, foregroundColor: t.onBar),
    dividerTheme: DividerThemeData(color: t.line),
  );
}

/// Warna satu pasangan dalam beberapa peran.
@immutable
class TeamColor {
  const TeamColor({
    required this.name,
    required this.strong,
    required this.bright,
    required this.deep,
    required this.tint,
  });

  /// Nama warna untuk label, misalnya "merah".
  final String name;

  /// Isi panel skor (teks putih di atasnya).
  final Color strong;

  /// Teks di latar gelap.
  final Color bright;

  /// Teks di latar terang.
  final Color deep;

  /// Kartu gelap berwarna tipis.
  final Color tint;
}

/// Pasangan warna untuk Pasangan A dan B, dipilih di Pengaturan.
@immutable
class TeamPalette {
  const TeamPalette({required this.id, required this.label, required this.a, required this.b});
  final String id;
  final String label;
  final TeamColor a, b;

  static const merahBiru = TeamPalette(
    id: 'merah-biru',
    label: 'Merah – Biru',
    a: TeamColor(
      name: 'merah',
      strong: Color(0xFFC0172B),
      bright: Color(0xFFFF6B7B),
      deep: DxColors.teamA,
      tint: Color(0xFF2A0C12),
    ),
    b: TeamColor(
      name: 'biru',
      strong: Color(0xFF2456E6),
      bright: Color(0xFF7FA3FF),
      deep: DxColors.teamB,
      tint: Color(0xFF0D1633),
    ),
  );

  static const emasPerak = TeamPalette(
    id: 'emas-perak',
    label: 'Emas – Perak',
    a: TeamColor(
      name: 'emas',
      strong: Color(0xFFB07F1E),
      bright: Color(0xFFF3D48A),
      deep: Color(0xFF8A5A00),
      tint: Color(0xFF2A2008),
    ),
    b: TeamColor(
      name: 'perak',
      strong: Color(0xFF5E6B78),
      bright: Color(0xFFC9D3DC),
      deep: Color(0xFF46525E),
      tint: Color(0xFF161B20),
    ),
  );

  static const hijauUngu = TeamPalette(
    id: 'hijau-ungu',
    label: 'Hijau – Ungu',
    a: TeamColor(
      name: 'hijau',
      strong: Color(0xFF1E8A4C),
      bright: Color(0xFF6BDB9A),
      deep: Color(0xFF157A3E),
      tint: Color(0xFF0B2416),
    ),
    b: TeamColor(
      name: 'ungu',
      strong: Color(0xFF6A3FC9),
      bright: Color(0xFFB9A2FF),
      deep: Color(0xFF5B2DB8),
      tint: Color(0xFF1A1033),
    ),
  );

  static const oranyeToska = TeamPalette(
    id: 'oranye-toska',
    label: 'Oranye – Toska',
    a: TeamColor(
      name: 'oranye',
      strong: Color(0xFFD45F0E),
      bright: Color(0xFFFFA866),
      deep: Color(0xFFB04E06),
      tint: Color(0xFF2B1505),
    ),
    b: TeamColor(
      name: 'toska',
      strong: Color(0xFF0E8A8A),
      bright: Color(0xFF62D9D4),
      deep: Color(0xFF0B7070),
      tint: Color(0xFF06221F),
    ),
  );

  static const all = [merahBiru, emasPerak, hijauUngu, oranyeToska];

  static TeamPalette byId(String? id) => all.firstWhere((p) => p.id == id, orElse: () => merahBiru);
}

/// Pasangan warna yang sedang dipakai (untuk label seperti "Pasangan A (merah)").
final paletteNotifier = ValueNotifier<TeamPalette>(TeamPalette.merahBiru);
