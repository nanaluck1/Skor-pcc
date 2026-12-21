import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app/stores.dart';
import '../../app/theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  void _set(VoidCallback change) {
    setState(change);
    AppSettings.save();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _saveBackup() async {
    try {
      final data = await Backup.export();
      final uri = await FilePicker.saveFile(
        fileName: Backup.fileName(DateTime.now()),
        bytes: utf8.encode(data),
        mimeType: 'application/json',
        dialogTitle: 'Simpan cadangan',
      );
      if (uri != null) _toast('Cadangan tersimpan.');
    } catch (_) {
      _toast('Gagal menyimpan cadangan. Coba "Kirim cadangan".');
    }
  }

  Future<void> _shareBackup() async {
    final data = await Backup.export();
    final name = Backup.fileName(DateTime.now());
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(utf8.encode(data), mimeType: 'application/json', name: name)],
        fileNameOverrides: [name],
        subject: 'Cadangan Skor PCC',
      ),
    );
  }

  Future<void> _restoreBackup() async {
    final PlatformFile? file;
    try {
      file = await FilePicker.pickFile(dialogTitle: 'Pilih file cadangan');
    } catch (_) {
      _toast('Tidak bisa membuka pemilih file.');
      return;
    }
    if (file == null) return;
    try {
      final r = await Backup.restore(utf8.decode(await file.readAsBytes(), allowMalformed: true));
      final extra = r.playersAdded > 0 ? ' dan ${r.playersAdded} nama pemain' : '';
      _toast(
        r.matchesAdded == 0 && r.playersAdded == 0
            ? 'Semua data di cadangan ini sudah ada.'
            : 'Berhasil: ${r.matchesAdded} pertandingan$extra ditambahkan.',
      );
    } on FormatException catch (e) {
      _toast(e.message);
    } catch (_) {
      _toast('File tidak bisa dibaca.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            SwitchListTile(
              title: const Text('Layar tetap menyala'),
              subtitle: const Text('Layar tidak mati sendiri selama papan skor terbuka'),
              value: AppSettings.keepScreenOn,
              onChanged: (v) => _set(() => AppSettings.keepScreenOn = v),
            ),
            SwitchListTile(
              title: const Text('Getar saat menekan tombol'),
              value: AppSettings.haptics,
              onChanged: (v) => _set(() => AppSettings.haptics = v),
            ),
            SwitchListTile(
              title: const Text('Countdown ${AppSettings.turnTimerSeconds} detik (ORADO)'),
              subtitle: const Text('Waktu tiap langkah pemain. Wasit menekan Reset setiap giliran berganti'),
              value: AppSettings.turnTimer,
              onChanged: (v) => _set(() => AppSettings.turnTimer = v),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                'Tampilan',
                style: TextStyle(fontWeight: FontWeight.w700, color: context.dx.text),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'system', icon: Icon(Icons.brightness_auto), label: Text('Ikuti HP')),
                  ButtonSegment(value: 'light', icon: Icon(Icons.light_mode_outlined), label: Text('Terang')),
                  ButtonSegment(value: 'dark', icon: Icon(Icons.dark_mode_outlined), label: Text('Gelap')),
                ],
                selected: {AppSettings.themeMode},
                onSelectionChanged: (v) => _set(() {
                  AppSettings.themeMode = v.first;
                  AppSettings.applyTheme();
                }),
              ),
            ),
            const SizedBox(height: 8),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                'Warna pasangan',
                style: TextStyle(fontWeight: FontWeight.w700, color: context.dx.text),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in TeamPalette.all)
                    _ThemeOption(
                      theme: (Theme.of(context).brightness == Brightness.dark ? DxTheme.pccGelap : DxTheme.pcc)
                          .withTeams(p),
                      label: p.label,
                      selected: AppSettings.paletteId == p.id,
                      onTap: () => _set(() {
                        AppSettings.paletteId = p.id;
                        AppSettings.applyTheme();
                      }),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Divider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: Text(
                'Cadangan data',
                style: TextStyle(fontWeight: FontWeight.w700, color: context.dx.text),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
              child: Text(
                'Simpan riwayat dan nama pemain ke file, supaya tidak hilang saat ganti HP atau hapus aplikasi.',
                style: TextStyle(color: context.dx.muted, fontSize: 13),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.save_alt),
              title: const Text('Simpan cadangan ke file'),
              subtitle: const Text('Pilih folder, misalnya Download atau Google Drive'),
              onTap: _saveBackup,
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Kirim cadangan'),
              subtitle: const Text('Lewat WhatsApp, email, atau aplikasi lain'),
              onTap: _shareBackup,
            ),
            ListTile(
              leading: const Icon(Icons.settings_backup_restore),
              title: const Text('Pulihkan dari cadangan'),
              subtitle: const Text('Data lama tetap ada, yang baru ditambahkan'),
              onTap: _restoreBackup,
            ),
            const SizedBox(height: 24),
            Center(
              child: Text('Skor PCC', style: TextStyle(color: context.dx.muted, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Contoh kecil tema: dua kotak skor dengan warna tema itu.
class _ThemeOption extends StatelessWidget {
  const _ThemeOption({required this.theme, required this.selected, required this.onTap, this.label});
  final DxTheme theme;
  final String? label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = theme;
    Widget box(Color bg, Color score, String n) => Expanded(
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
        child: Text(
          n,
          style: TextStyle(color: score, fontWeight: FontWeight.w900, fontSize: 22),
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: selected,
      label: 'Tema ${t.label}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 160,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: t.bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? context.dx.accent : context.dx.line, width: selected ? 3 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  box(t.cardA, t.cardScoreA, '74'),
                  const SizedBox(width: 6),
                  box(t.cardB, t.cardScoreB, '58'),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label ?? t.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: t.text, fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (selected) Icon(Icons.check_circle, size: 18, color: t.accent),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
