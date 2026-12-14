import 'package:material_ui/material_ui.dart';

import 'app/brand.dart';
import 'app/match_controller.dart';
import 'app/stores.dart';
import 'app/theme.dart';
import 'rules/rules.dart';
import 'features/history/history_screen.dart';
import 'features/new_match/new_match_screen.dart';
import 'features/scoreboard/scoreboard_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/stats/stats_screen.dart';
import 'turnamen/api.dart';
import 'turnamen/home_card.dart';
import 'turnamen/store.dart';
import 'turnamen/turnamen_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.load();
  await TourStore.init();
  runApp(const SkorPccApp());
}

class SkorPccApp extends StatelessWidget {
  const SkorPccApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([themeNotifier, darkThemeNotifier, themeModeNotifier]),
      builder: (_, _) => MaterialApp(
        title: kTurnamen ? 'Skor PCC Turnamen' : 'Skor PCC',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(themeNotifier.value),
        darkTheme: buildTheme(darkThemeNotifier.value),
        themeMode: themeModeNotifier.value,
        home: const HomeScreen(),
      ),
    );
  }
}

/// Beranda: lanjutkan pertandingan, mulai baru, ringkasan, dan riwayat terakhir.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  MatchController? _saved;
  List<HistoryEntry> _history = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await AppSettings.load();
    final m = await MatchController.loadSaved();
    final h = await HistoryStore.list();
    if (mounted) {
      setState(() {
        _saved = m;
        _history = h;
      });
    }
  }

  Future<void> _open(Widget screen) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    _load();
  }

  /// Pasangan dengan kemenangan pertandingan terbanyak di riwayat.
  (String, int)? _topPair() {
    final wins = <String, (String, int)>{};
    for (final e in _history) {
      final s = e.match.state;
      if (s.teamA.sets == s.teamB.sets) continue;
      final team = s.teamA.sets > s.teamB.sets ? Team.a : Team.b;
      final raw = team == Team.a ? e.match.names.a : e.match.names.b;
      if (raw.trim().isEmpty) continue;
      final key = raw.trim().toLowerCase();
      final prev = wins[key];
      wins[key] = (prev?.$1 ?? raw.trim(), (prev?.$2 ?? 0) + 1);
    }
    if (wins.isEmpty) return null;
    return wins.values.reduce((a, b) => b.$2 > a.$2 ? b : a);
  }

  void _onNav(int i) {
    switch (i) {
      case 1:
        _open(const HistoryScreen());
      case 2:
        _open(const StatsScreen());
      case 3:
        _open(const SettingsScreen());
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final saved = _saved;
    final canContinue = saved != null && saved.canUndo;
    final now = DateTime.now();
    final weekCount = _history.where((e) => now.difference(e.match.startedAt).inDays < 7).length;
    final top = _topPair();
    final tile = BoxDecoration(
      color: t.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: t.line),
    );
    return Scaffold(
      body: Column(
        children: [
          const PccHeader(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              children: [
                if (canContinue) ...[
                  _ContinueCard(
                    match: saved,
                    onTap: () => _open(ScoreboardScreen(controller: saved)),
                  ),
                  const SizedBox(height: 16),
                ],
                if (kTurnamen) ...[
                  TourHomeCard(key: ValueKey(_history.length), onTap: () => _open(const TurnamenScreen())),
                  const SizedBox(height: 16),
                ],
                Text(
                  'MULAI MAIN',
                  style: TextStyle(fontFamily: kDisplayFont, fontWeight: FontWeight.w800, fontSize: 24, color: t.text),
                ),
                const SizedBox(height: 8),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 1.45,
                  children: [
                    for (final m in GameMode.values)
                      _ModeCard(
                        mode: m,
                        onTap: () => _open(NewMatchScreen(mode: m)),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: tile,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MINGGU INI',
                              style: TextStyle(
                                color: t.muted,
                                fontSize: 11,
                                letterSpacing: 1,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              '$weekCount',
                              style: TextStyle(
                                fontFamily: kDisplayFont,
                                color: t.text,
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text('pertandingan', style: TextStyle(color: t.muted, fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 7,
                      child: GestureDetector(
                        onTap: () => _open(const StatsScreen()),
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: tile,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PALING SERING MENANG',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: t.muted,
                                  fontSize: 11,
                                  letterSpacing: 1,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                top?.$1 ?? 'Belum ada',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(color: t.text, fontSize: 16, fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                top == null ? 'Selesaikan pertandingan dulu' : '${top.$2} kali menang',
                                style: TextStyle(color: t.primary, fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Riwayat terakhir',
                        style: TextStyle(color: t.text, fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                    ),
                    TextButton(onPressed: () => _open(const HistoryScreen()), child: const Text('Lihat semua')),
                  ],
                ),
                if (_history.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Belum ada pertandingan tersimpan.',
                      style: TextStyle(color: t.muted, fontStyle: FontStyle.italic),
                    ),
                  ),
                for (final e in _history.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => _open(HistoryDetailScreen(entry: e)),
                        child: Ink(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: tile,
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${e.match.names.of(Team.a)} vs ${e.match.names.of(Team.b)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(color: t.text, fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      '${formatDateTimeShort(e.match.startedAt)} • ${e.match.rules.targetLabel}',
                                      style: TextStyle(color: t.muted, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '${e.match.state.teamA.sets}',
                                      style: TextStyle(color: t.teamA),
                                    ),
                                    const TextSpan(text: ' - '),
                                    TextSpan(
                                      text: '${e.match.state.teamB.sets}',
                                      style: TextStyle(color: t.teamB),
                                    ),
                                  ],
                                ),
                                style: TextStyle(
                                  fontFamily: kDisplayFont,
                                  color: t.text,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: 0,
        onDestinationSelected: _onNav,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Beranda'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Riwayat'),
          NavigationDestination(icon: Icon(Icons.leaderboard_outlined), label: 'Statistik'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Pengaturan'),
        ],
      ),
    );
  }
}

/// Kartu mode di beranda.
class _ModeCard extends StatelessWidget {
  const _ModeCard({required this.mode, required this.onTap});
  final GameMode mode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final (color, line1, line2) = switch (mode) {
      GameMode.orado => (DxColors.pccRed, 'Target 101', 'Balak berjalan 0–6'),
      GameMode.pordi => (DxColors.pccBlue, 'Target 7', 'Gocokan'),
      GameMode.fkd => (const Color(0xFF0F7A55), 'Balak 0–6', 'Poin terbanyak menang'),
      GameMode.manual => (t.text, 'Ketik target', 'Contoh 151, 201'),
    };
    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: mode == GameMode.orado ? DxColors.pccRed : t.line, width: 2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  mode.label,
                  style: TextStyle(
                    fontFamily: kDisplayFont,
                    fontWeight: FontWeight.w800,
                    fontSize: 28,
                    color: color,
                    height: 1,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                line1,
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: t.text),
              ),
              Text(
                line2,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: t.muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu "Lanjutkan pertandingan" dengan skor yang sedang berjalan.
class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.match, required this.onTap});
  final MatchController match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = match.state;
    final setNo = s.teamA.sets + s.teamB.sets + (s.setOver ? 0 : 1);
    Widget side(Team team, CrossAxisAlignment align) => Expanded(
      child: Column(
        crossAxisAlignment: align,
        children: [
          Text(
            match.names.of(team),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14),
          ),
          Text(
            '${s.score(team).points}',
            style: const TextStyle(
              fontFamily: kDisplayFont,
              color: Colors.white,
              fontSize: 44,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
        ],
      ),
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            color: DxColors.pccDark,
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 16, offset: Offset(0, 6))],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'LANJUTKAN PERTANDINGAN',
                      style: TextStyle(
                        color: DxColors.pccGold,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  Text(
                    match.rules.usesBalak
                        ? '${match.rules.mode.label} • Set ${setNo < 1 ? 1 : setNo} • Balak ${s.balak}'
                        : '${match.rules.mode.label} • Set ${setNo < 1 ? 1 : setNo}',
                    style: const TextStyle(color: Color(0xFFBDB6AE), fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  side(Team.a, CrossAxisAlignment.start),
                  const Text(
                    'VS',
                    style: TextStyle(
                      fontFamily: kDisplayFont,
                      color: Color(0xFF7C766F),
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  side(Team.b, CrossAxisAlignment.end),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
