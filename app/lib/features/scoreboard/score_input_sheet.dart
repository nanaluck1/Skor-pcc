import 'package:material_ui/material_ui.dart';

import '../../app/stores.dart';
import '../../app/theme.dart';
import '../../rules/rules.dart';

/// Lembar input untuk pasangan [team]: poin putaran, atau pelanggaran lawan.
/// Mengembalikan event yang siap diterapkan, atau null bila dibatalkan.
Future<MatchEvent?> showScoreInput(
  BuildContext context, {
  required Match match,
  required TeamNames names,
  required Team team,
  List<String> recentNotes = const [],
  bool violation = false,
}) {
  return showModalBottomSheet<MatchEvent>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ScoreInputSheet(
      match: match,
      names: names,
      team: team,
      recentNotes: recentNotes,
      startWithViolation: violation,
    ),
  );
}

class _ScoreInputSheet extends StatefulWidget {
  const _ScoreInputSheet({
    required this.match,
    required this.names,
    required this.team,
    required this.recentNotes,
    this.startWithViolation = false,
  });
  final bool startWithViolation;
  final Match match;
  final TeamNames names;
  final Team team;
  final List<String> recentNotes;

  @override
  State<_ScoreInputSheet> createState() => _ScoreInputSheetState();
}

class _ScoreInputSheetState extends State<_ScoreInputSheet> {
  late bool _violationTab = widget.startWithViolation;
  String _value = '';
  String? _code;
  String? _sub;
  late Team _offender = widget.team.other;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  RuleSet get rules => widget.match.rules;
  ViolationDef? get _def => _code == null ? null : rules.violation(_code!);
  Team get _receiver => _violationTab ? _offender.other : widget.team;
  Color get _color => _receiver == Team.a ? context.dx.teamA : context.dx.teamB;

  void _press(String k) {
    AppSettings.tap();
    if (_def?.losesSet ?? false) return;
    setState(() {
      if (k == 'C') {
        _value = '';
      } else if (k == '⌫') {
        _value = _value.isEmpty ? '' : _value.substring(0, _value.length - 1);
      } else if (_value.length < 3) {
        _value = (_value == '0' ? '' : _value) + k;
      }
    });
  }

  void _pickOffender(Team t) => setState(() {
    _offender = t;
    _prefill();
  });

  void _pickCode(String? c) => setState(() {
    _code = c;
    _sub = null;
    _prefill();
  });

  /// ORADO/PORDI: isi poin denda resmi (tetap bisa diubah dengan tombol angka).
  void _prefill() {
    if (!rules.officialViolations) return;
    final c = _code;
    final pts = c == null ? null : widget.match.defaultViolationPoints(c, _offender);
    _value = pts == null ? '' : '$pts';
  }

  /// Keterangan hitungan: pelanggaran ringan ORADO dan kartu kuning PORDI.
  String? _countInfo(ViolationDef d) {
    final who = widget.names.of(_offender);
    if (d.alternatingWarning) {
      final n = widget.match.lightCountInSet(_offender) + 1;
      return 'Pelanggaran ringan ke-$n untuk $who di set ini: ${n.isEven ? '+${d.points} poin' : 'peringatan (0 poin)'}.';
    }
    if (d.card == ViolationCard.yellow) {
      final n = widget.match.yellowCountInSet(_offender) + 1;
      return n.isEven
          ? 'Kartu kuning ke-$n untuk $who: akumulasi 2 kartu kuning = KARTU MERAH, kalah set.'
          : 'Kartu kuning ke-$n untuk $who (2 kartu kuning = kartu merah, kalah set).';
    }
    return null;
  }

  void _openViolationTab() {
    setState(() {
      _violationTab = true;
      _value = '';
      _sub = null;
      _code = null;
    });
  }

  Future<void> _submit() async {
    final n = int.tryParse(_value);
    if (!_violationTab) {
      if (n == null || n <= 0) return _toast('Masukkan poin lebih dari 0.');
      if (n > rules.bigValueThreshold && !await _confirmBig(n)) return;
      if (mounted) Navigator.pop(context, RoundScored(widget.team, n));
      return;
    }
    final d = _def;
    if (d == null) return _toast('Pilih jenis pelanggaran dulu.');
    if (d.subTypes.isNotEmpty && _sub == null) return _toast('Pilih rincian pelanggaran.');
    final note = _note.text.trim();
    if (d.requiresNote && note.isEmpty) return _toast('Tulis keterangan pelanggarannya.');
    if (!d.losesSet) {
      if (n == null) return _toast('Masukkan poin denda (0 untuk peringatan).');
      if (n > rules.bigValueThreshold && !await _confirmBig(n)) return;
    }
    if (mounted) {
      Navigator.pop(
        context,
        ViolationCommitted(
          code: d.code,
          offender: _offender,
          points: d.losesSet ? null : n,
          subType: _sub,
          note: d.requiresNote ? note : null,
        ),
      );
    }
  }

  Future<bool> _confirmBig(int n) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Yakin $n poin?'),
        content: const Text('Angkanya lebih besar dari biasanya. Periksa lagi sebelum disimpan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Periksa lagi')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ya, simpan')),
        ],
      ),
    );
    return ok ?? false;
  }

  void _toast(String msg) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    final names = widget.names;
    final d = _def;
    final losesSet = d?.losesSet ?? false;
    final mq = MediaQuery.of(context);
    final landscape = mq.size.aspectRatio > 1.2;

    final header = <Widget>[
      SegmentedButton<bool>(
        segments: const [
          ButtonSegment(value: false, label: Text('Poin putaran'), icon: Icon(Icons.add_circle_outline)),
          ButtonSegment(value: true, label: Text('Pelanggaran'), icon: Icon(Icons.flag_outlined)),
        ],
        selected: {_violationTab},
        onSelectionChanged: (s) => s.first
            ? _openViolationTab()
            : setState(() {
                _violationTab = false;
                _value = '';
              }),
      ),
      const SizedBox(height: 12),
      if (!_violationTab)
        Text(
          '${names.of(widget.team)} menang ${rules.roundWord.toLowerCase()} '
          '${widget.match.state.roundNumber}${rules.usesBalak ? ' (Balak ${widget.match.state.balak})' : ''}',
          textAlign: TextAlign.center,
          style: TextStyle(color: _color, fontWeight: FontWeight.w700),
        ),
      if (_violationTab) ...[
        const Text('Siapa yang melanggar?', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        SegmentedButton<Team>(
          segments: [
            ButtonSegment(
              value: Team.a,
              label: Text(names.of(Team.a), overflow: TextOverflow.ellipsis),
            ),
            ButtonSegment(
              value: Team.b,
              label: Text(names.of(Team.b), overflow: TextOverflow.ellipsis),
            ),
          ],
          selected: {_offender},
          onSelectionChanged: (s) => _pickOffender(s.first),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _code,
          isExpanded: true,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            isDense: true,
            labelText: 'Jenis pelanggaran',
          ),
          items: [
            for (final v in rules.violations)
              DropdownMenuItem(
                value: v.code,
                child: Text(v.label, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: _pickCode,
        ),
        const SizedBox(height: 10),
        if (d != null && d.subTypes.isNotEmpty) ...[
          DropdownButtonFormField<String>(
            key: ValueKey('sub-${d.code}'),
            initialValue: _sub,
            isExpanded: true,
            decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true, labelText: 'Rincian'),
            items: [
              for (final t in d.subTypes)
                DropdownMenuItem(
                  value: t,
                  child: Text(t, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: (v) => setState(() => _sub = v),
          ),
          const SizedBox(height: 10),
        ],
        if (d != null && d.requiresNote) ...[
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            maxLength: 80,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              isDense: true,
              labelText: 'Keterangan pelanggaran (wajib)',
              hintText: 'contoh: main HP',
            ),
          ),
          if (widget.recentNotes.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 0,
              children: [
                for (final n in widget.recentNotes)
                  ActionChip(label: Text(n), onPressed: () => setState(() => _note.text = n)),
              ],
            ),
        ],
        if (d != null) Text(d.info, style: TextStyle(color: context.dx.muted, fontSize: 13)),
        if (d != null && _countInfo(d) != null) ...[
          const SizedBox(height: 4),
          Text(
            _countInfo(d)!,
            style: TextStyle(color: context.dx.teamA, fontSize: 13, fontWeight: FontWeight.w700),
          ),
        ],
        if (d != null && !rules.officialViolations && !d.requiresNote)
          Text(
            'Ketik denda dengan tombol angka (0 = peringatan).',
            style: TextStyle(color: context.dx.muted, fontSize: 13),
          ),
      ],
    ];

    final display = Container(
      padding: EdgeInsets.symmetric(vertical: landscape ? 4 : 8),
      decoration: BoxDecoration(
        color: context.dx.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.dx.line),
      ),
      child: Column(
        children: [
          Text(
            _value.isEmpty ? '0' : _value,
            style: TextStyle(
              fontFamily: kDisplayFont,
              fontSize: landscape ? 48 : 64,
              fontWeight: FontWeight.w800,
              color: _color,
              height: 1.1,
            ),
          ),
          Text('poin untuk ${names.of(_receiver)}', style: TextStyle(color: context.dx.muted)),
        ],
      ),
    );

    final save = FilledButton(
      onPressed: _submit,
      style: FilledButton.styleFrom(minimumSize: Size.fromHeight(landscape ? 48 : 56)),
      child: Text(
        _violationTab ? 'Catat pelanggaran' : 'Simpan poin',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
      ),
    );

    // Jarak bawah: keyboard, atau tombol navigasi HP.
    final bottom = mq.viewInsets.bottom > 0 ? mq.viewInsets.bottom : mq.viewPadding.bottom;

    if (landscape) {
      // Layar mendatar: isian di kiri, tombol angka di kanan, tinggi tombol menyesuaikan layar.
      final keyH = ((mq.size.height - mq.viewPadding.vertical - 120) / 4 - 8).clamp(36.0, 64.0);
      return Padding(
        padding: EdgeInsets.fromLTRB(16 + mq.viewPadding.left, 0, 16 + mq.viewPadding.right, 12 + bottom),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...header,
                    const SizedBox(height: 10),
                    if (!losesSet) display,
                    const SizedBox(height: 10),
                    save,
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            if (!losesSet)
              Expanded(
                child: _Keypad(onPress: _press, keyHeight: keyH),
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...header,
            const SizedBox(height: 12),
            if (!losesSet) ...[display, const SizedBox(height: 10), _Keypad(onPress: _press, keyHeight: 56)],
            const SizedBox(height: 12),
            save,
          ],
        ),
      ),
    );
  }
}

class _Keypad extends StatelessWidget {
  const _Keypad({required this.onPress, required this.keyHeight});
  final void Function(String) onPress;
  final double keyHeight;

  @override
  Widget build(BuildContext context) {
    const rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
      ['C', '0', '⌫'],
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (final k in row) ...[
                  Expanded(
                    child: SizedBox(
                      height: keyHeight,
                      child: FilledButton.tonal(
                        onPressed: () => onPress(k),
                        style: FilledButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          textStyle: TextStyle(
                            fontFamily: kDisplayFont,
                            fontSize: keyHeight < 48 ? 24 : 30,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        child: k == '⌫'
                            ? const Icon(Icons.backspace_outlined, semanticLabel: 'hapus')
                            : Text(k, semanticsLabel: k == 'C' ? 'kosongkan' : k),
                      ),
                    ),
                  ),
                  if (k != row.last) const SizedBox(width: 8),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
