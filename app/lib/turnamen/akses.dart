import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../app/theme.dart';
import '../rules/rules.dart';
import 'api.dart';
import 'store.dart';

/// Masuk / keluar PIN mandat, plus pintu ke log perubahan dan Daftar Pemain.
Future<void> showTourAccessSheet(BuildContext context, {String? leagueId}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (ctx) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
    child: _AccessSheet(leagueId: leagueId),
  ),
);

class _AccessSheet extends StatefulWidget {
  const _AccessSheet({this.leagueId});
  final String? leagueId;

  @override
  State<_AccessSheet> createState() => _AccessSheetState();
}

class _AccessSheetState extends State<_AccessSheet> {
  final _pin = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final pin = _pin.text.trim();
    if (pin.length < 4) {
      setState(() => _error = 'PIN minimal 4 angka.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final s = await TourStore.api.login(pin);
      if (s == null) {
        setState(() => _error = 'PIN salah, sudah dicabut, atau sudah habis masa berlakunya.');
      } else {
        await TourStore.setSession(s);
        if (TourStore.pendingCount.value > 0) await TourStore.flush();
        if (mounted) Navigator.pop(context);
      }
    } on TourApiError catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _logout() async {
    final s = TourStore.session.value;
    if (s != null) {
      try {
        await TourStore.api.logout(s.token);
      } on TourApiError {
        // Tetap keluar di HP walau server tidak terjangkau.
      }
    }
    await TourStore.setSession(null);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final s = TourStore.session.value;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: s == null
              ? [
                  Text(
                    'Masuk PIN mandat',
                    style: TextStyle(color: t.text, fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'PIN dibuat Ketua di portal PCC (menu Turnamen → Mandat). '
                    'Tanpa PIN, turnamen tetap bisa dilihat, tapi hasil tidak bisa dikirim.',
                    style: TextStyle(color: t.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _pin,
                    autofocus: true,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(12)],
                    onSubmitted: (_) => _login(),
                    decoration: InputDecoration(
                      border: const OutlineInputBorder(),
                      labelText: 'PIN',
                      errorText: _error,
                      errorMaxLines: 3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _busy ? null : _login,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    child: _busy
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('MASUK'),
                  ),
                ]
              : [
                  Row(
                    children: [
                      const Icon(Icons.verified_user, color: DxColors.pccGold),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.label,
                          style: TextStyle(color: t.text, fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.expiresAt == null
                        ? 'Mandat tanpa batas waktu.'
                        : 'Berlaku sampai ${formatDateTimeShort(s.expiresAt!.toLocal())}.',
                    style: TextStyle(color: t.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.history),
                    title: const Text('Log perubahan turnamen'),
                    onTap: () {
                      final nav = Navigator.of(context)..pop();
                      nav.push(MaterialPageRoute(builder: (_) => AuditLogScreen(leagueId: widget.leagueId)));
                    },
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.people_outline),
                    title: const Text('Kelola Daftar Pemain'),
                    onTap: () {
                      final nav = Navigator.of(context)..pop();
                      nav.push(MaterialPageRoute(builder: (_) => const PlayersAdminScreen()));
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout),
                    label: const Text('KELUAR'),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  ),
                ],
        ),
      ),
    );
  }
}

/// Log perubahan: siapa, kapan, dari portal atau aplikasi, apa yang berubah.
class AuditLogScreen extends StatefulWidget {
  const AuditLogScreen({super.key, this.leagueId});
  final String? leagueId;

  @override
  State<AuditLogScreen> createState() => _AuditLogScreenState();
}

class _AuditLogScreenState extends State<AuditLogScreen> {
  List<AuditEntry>? _items;
  String? _error;
  bool _onlyThis = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = TourStore.session.value;
    if (s == null) {
      setState(() => _error = 'Masuk PIN mandat dulu.');
      return;
    }
    setState(() {
      _items = null;
      _error = null;
    });
    try {
      final list = await TourStore.api.auditLog(s.token, leagueId: _onlyThis ? widget.leagueId : null);
      if (mounted) setState(() => _items = list);
    } on TourApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final items = _items;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Log perubahan'),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      body: Column(
        children: [
          if (widget.leagueId != null)
            SwitchListTile(
              title: const Text('Hanya turnamen ini'),
              value: _onlyThis,
              onChanged: (v) {
                setState(() => _onlyThis = v);
                _load();
              },
            ),
          Expanded(
            child: _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(_error!, textAlign: TextAlign.center),
                    ),
                  )
                : items == null
                ? const Center(child: CircularProgressIndicator())
                : items.isEmpty
                ? Center(
                    child: Text('Belum ada perubahan tercatat.', style: TextStyle(color: t.muted)),
                  )
                : ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => Divider(height: 1, color: t.line),
                    itemBuilder: (_, i) {
                      final e = items[i];
                      return ListTile(
                        title: Text(e.detail),
                        subtitle: Text(
                          [
                            if (e.at != null) formatDateTimeShort(e.at!),
                            e.actor,
                            e.source == 'aplikasi' ? 'aplikasi' : 'portal',
                            if (!_onlyThis || widget.leagueId == null) e.leagueName,
                          ].where((x) => x.isNotEmpty).join(' • '),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Daftar Pemain bersama (nama panggilan). Hanya pemegang mandat / pengurus yang bisa mengubah.
class PlayersAdminScreen extends StatefulWidget {
  const PlayersAdminScreen({super.key});

  @override
  State<PlayersAdminScreen> createState() => _PlayersAdminScreenState();
}

class _PlayersAdminScreenState extends State<PlayersAdminScreen> {
  List<SharedPlayer> _players = const [];
  final _filter = TextEditingController();
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _filter.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final list = await TourStore.syncPlayers();
    if (mounted) {
      setState(() {
        _players = list;
        _loading = false;
      });
    }
  }

  Future<void> _edit([SharedPlayer? p]) async {
    final s = TourStore.session.value;
    if (s == null) return;
    final c = TextEditingController(text: p?.nama ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(p == null ? 'Tambah pemain' : 'Ubah nama'),
        content: TextField(
          controller: c,
          autofocus: true,
          maxLength: 40,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Nama panggilan'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Simpan')),
        ],
      ),
    );
    c.dispose();
    if (name == null || name.trim().isEmpty) return;
    await _run(() => TourStore.api.savePlayer(s.token, p?.id, name.trim()));
  }

  Future<void> _delete(SharedPlayer p) async {
    final s = TourStore.session.value;
    if (s == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hapus "${p.nama}"?'),
        content: const Text('Nama dihapus dari Daftar Pemain di semua HP. Hasil turnamen tidak berubah.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok == true) await _run(() => TourStore.api.deletePlayer(s.token, p.id));
  }

  Future<void> _run(Future<void> Function() f) async {
    try {
      await f();
      await _load();
    } on TourApiError catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final q = _filter.text.trim().toLowerCase();
    final list = q.isEmpty ? _players : _players.where((p) => p.nama.toLowerCase().contains(q)).toList();
    final canEdit = TourStore.session.value != null;
    return Scaffold(
      appBar: AppBar(title: Text('Daftar Pemain (${_players.length})')),
      floatingActionButton: canEdit
          ? FloatingActionButton.extended(
              onPressed: _edit,
              icon: const Icon(Icons.person_add),
              label: const Text('Tambah'),
            )
          : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _filter,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cari nama', isDense: true),
            ),
          ),
          if (_loading) const LinearProgressIndicator(),
          Expanded(
            child: list.isEmpty
                ? Center(
                    child: Text(_loading ? '' : 'Belum ada nama.', style: TextStyle(color: t.muted)),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 88),
                    itemCount: list.length,
                    itemBuilder: (_, i) => ListTile(
                      title: Text(list[i].nama),
                      onTap: canEdit ? () => _edit(list[i]) : null,
                      trailing: canEdit
                          ? IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => _delete(list[i]))
                          : null,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
