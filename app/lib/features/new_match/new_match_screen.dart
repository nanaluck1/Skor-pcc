import 'package:material_ui/material_ui.dart';

import '../../app/match_controller.dart';
import '../../app/stores.dart';
import '../../app/theme.dart';
import '../../rules/rules.dart';
import '../../turnamen/api.dart';
import '../../turnamen/store.dart';
import '../scoreboard/scoreboard_screen.dart';

/// Pilih mode (ORADO, PORDI, FKD, MANUAL) dan nama pasangan, lalu buka papan skor.
class NewMatchScreen extends StatefulWidget {
  const NewMatchScreen({super.key, this.mode = GameMode.orado, this.nameA, this.nameB, this.tourLink});

  /// Mode yang dipilih dari beranda.
  final GameMode mode;

  /// Nama pasangan yang sudah terisi (partai turnamen).
  final String? nameA, nameB;

  /// Partai turnamen yang dimainkan; hasilnya bisa dikirim setelah selesai.
  final TourLink? tourLink;

  @override
  State<NewMatchScreen> createState() => _NewMatchScreenState();
}

class _NewMatchScreenState extends State<NewMatchScreen> {
  late GameMode _mode = widget.mode;
  final _customTarget = TextEditingController();
  bool _usesBalak = true;
  late final _nameA = TextEditingController(text: widget.nameA ?? '');
  late final _nameB = TextEditingController(text: widget.nameB ?? '');
  final _focusA = FocusNode();
  final _focusB = FocusNode();
  List<String> _players = const [];

  /// Daftar Pemain bersama (nama panggilan) dari server, disimpan di HP.
  List<SharedPlayer> _shared = const [];

  /// Kolom nama yang terakhir disentuh: saran pemain mengisi kolom ini.
  bool _editingB = false;

  @override
  void initState() {
    super.initState();
    PlayerStore.list().then((p) {
      if (mounted) setState(() => _players = p);
    });
    TourStore.cachedPlayers()
        .then((p) {
          if (mounted) setState(() => _shared = p);
          return TourStore.syncPlayers();
        })
        .then((p) {
          if (mounted) setState(() => _shared = p);
        });
    for (final (f, isB) in [(_focusA, false), (_focusB, true)]) {
      f.addListener(() {
        if (f.hasFocus) setState(() => _editingB = isB);
      });
    }
  }

  TextEditingController get _target => _editingB ? _nameB : _nameA;

  /// Potongan nama yang sedang diketik (setelah "/" terakhir).
  String get _token {
    final x = _target.text;
    final i = x.lastIndexOf('/');
    return (i < 0 ? x : x.substring(i + 1)).trim().toLowerCase();
  }

  /// Saran dari Daftar Pemain untuk potongan yang sedang diketik.
  List<String> get _suggestions {
    final q = _token;
    final taken = {
      for (final part in [..._nameA.text.split('/'), ..._nameB.text.split('/')]) part.trim().toLowerCase(),
    }..remove(q);
    final names = _shared.map((p) => p.nama).where((n) => !taken.contains(n.toLowerCase()));
    if (q.isEmpty) return names.take(12).toList();
    final starts = names.where((n) => n.toLowerCase().startsWith(q));
    final contains = names.where((n) => !n.toLowerCase().startsWith(q) && n.toLowerCase().contains(q));
    return [...starts, ...contains].take(12).toList();
  }

  /// Ganti potongan yang sedang diketik dengan nama pemain; pemain kedua dipisah "/".
  void _useShared(String name) {
    final c = _target;
    final x = c.text;
    final i = x.lastIndexOf('/');
    final head = i < 0 ? '' : '${x.substring(0, i).trimRight()} / ';
    final complete = i >= 0;
    final text = complete ? '$head$name' : '$name / ';
    setState(() {
      c.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      if (complete && !_editingB && _nameB.text.trim().isEmpty) {
        _editingB = true;
        _focusB.requestFocus();
      } else {
        (_editingB ? _focusB : _focusA).requestFocus();
      }
    });
  }

  /// Isi kolom nama yang masih kosong (A dulu, lalu B).
  void _usePlayer(String name) {
    setState(() {
      if (_nameA.text.trim().isEmpty) {
        _nameA.text = name;
      } else {
        _nameB.text = name;
      }
    });
  }

  Future<void> _forgetPlayer(String name) async {
    await PlayerStore.delete(name);
    final p = await PlayerStore.list();
    if (mounted) setState(() => _players = p);
  }

  @override
  void dispose() {
    _customTarget.dispose();
    _nameA.dispose();
    _nameB.dispose();
    _focusA.dispose();
    _focusB.dispose();
    super.dispose();
  }

  static String modeInfo(GameMode m) => switch (m) {
    GameMode.orado => 'Target 101 poin, balak berjalan 0 sampai 6. Pelanggaran dan denda sesuai aturan resmi ORADO.',
    GameMode.pordi => 'Target 7 poin, hitungan per gocokan. Pelanggaran dan denda sesuai aturan resmi PB PORDI.',
    GameMode.fkd =>
      'Main 7 putaran berurutan, Balak 0 sampai Balak 6. Poin terbanyak menang set. '
          'Kalau masih seri, lanjut lagi dari Balak 0 dan pasangan yang unggul langsung menang. '
          'Pelanggaran umum, denda diketik sendiri.',
    GameMode.manual => 'Target poin diketik sendiri. Pelanggaran umum, denda diketik sendiri.',
  };

  Future<void> _start() async {
    final t = int.tryParse(_customTarget.text.trim());
    if (_mode == GameMode.manual && (t == null || t < 1 || t > 9999)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Ketik target poin, angka 1 sampai 9999.')));
      return;
    }
    // Pertandingan lama yang belum diselesaikan otomatis masuk Riwayat.
    final old = await MatchController.loadSaved();
    if (old != null && old.canUndo) await HistoryStore.add(old);
    await PlayerStore.remember([_nameA.text, _nameB.text]);
    if (!mounted) return;
    final rules = _mode == GameMode.manual ? RuleSet(target: t!, usesBalak: _usesBalak) : RuleSet.forMode(_mode);
    String clean(String s) => s.trim().replaceAll(RegExp(r'\s*/\s*$'), '').replaceAll(RegExp(r'\s*/\s*'), ' / ');
    final controller = MatchController(Match.start(rules), TeamNames(a: clean(_nameA.text), b: clean(_nameB.text)))
      ..save();
    final link = widget.tourLink;
    if (link != null) await TourStore.link(controller.id, link);
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => ScoreboardScreen(controller: controller)));
  }

  static Widget _fit(String text) => FittedBox(fit: BoxFit.scaleDown, child: Text(text, maxLines: 1));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.tourLink == null ? 'Pertandingan baru' : 'Partai turnamen')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.tourLink != null) ...[
              Text(
                widget.tourLink!.label,
                style: TextStyle(color: context.dx.accentText, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
            ],
            const _Label('Mode'),
            SegmentedButton<GameMode>(
              showSelectedIcon: false,
              segments: [for (final m in GameMode.values) ButtonSegment(value: m, label: _fit(m.label))],
              selected: {_mode},
              onSelectionChanged: (v) => setState(() => _mode = v.first),
            ),
            const SizedBox(height: 8),
            Text(modeInfo(_mode), style: TextStyle(color: context.dx.muted, fontSize: 13)),
            if (_mode == GameMode.manual) ...[
              const SizedBox(height: 16),
              const _Label('Target poin'),
              TextField(
                controller: _customTarget,
                autofocus: true,
                keyboardType: TextInputType.number,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(border: OutlineInputBorder(), hintText: 'contoh: 151'),
              ),
              const SizedBox(height: 16),
              const _Label('Cara main'),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Balak berjalan')),
                  ButtonSegment(value: false, label: Text('Gocokan saja')),
                ],
                selected: {_usesBalak},
                onSelectionChanged: (s) => setState(() => _usesBalak = s.first),
              ),
            ],
            const SizedBox(height: 24),
            const _Label('Nama pasangan (boleh dikosongkan)'),
            TextField(
              controller: _nameA,
              focusNode: _focusA,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Pasangan A (${paletteNotifier.value.a.name})',
                prefixIcon: Icon(Icons.circle, color: context.dx.teamA),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameB,
              focusNode: _focusB,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Pasangan B (${paletteNotifier.value.b.name})',
                prefixIcon: Icon(Icons.circle, color: context.dx.teamB),
              ),
            ),
            if (_shared.isNotEmpty && (_focusA.hasFocus || _focusB.hasFocus) && _suggestions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Daftar Pemain PCC → pasangan ${_editingB ? 'B' : 'A'} (pisahkan 2 pemain dengan "/")',
                style: TextStyle(color: context.dx.muted, fontSize: 12),
              ),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 0,
                children: [
                  for (final p in _suggestions)
                    ActionChip(
                      avatar: const Icon(Icons.person, size: 16),
                      label: Text(p),
                      onPressed: () => _useShared(p),
                    ),
                ],
              ),
            ],
            if (_players.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text('Nama tersimpan (ketuk untuk memakai)', style: TextStyle(color: context.dx.muted, fontSize: 12)),
              const SizedBox(height: 4),
              Wrap(
                spacing: 6,
                runSpacing: 0,
                children: [
                  for (final p in _players)
                    InputChip(
                      label: Text(p),
                      onPressed: () => _usePlayer(p),
                      onDeleted: () => _forgetPlayer(p),
                      deleteButtonTooltipMessage: 'Hapus nama',
                    ),
                ],
              ),
            ],
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: _start,
              icon: const Icon(Icons.play_arrow),
              label: const Text('MULAI PERTANDINGAN'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
            ),
          ],
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: TextStyle(fontWeight: FontWeight.w700, color: context.dx.text),
    ),
  );
}
