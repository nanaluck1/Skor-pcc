import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/stores.dart';
import '../../app/theme.dart';

/// Hitung mundur waktu per langkah pemain (ORADO). Wasit menekan
/// "Reset" setiap kali giliran berpindah; waktu mulai lagi dari [seconds].
/// Saat habis, HP bergetar dan angka berubah merah.
class TurnTimer extends StatefulWidget {
  const TurnTimer({super.key, this.seconds = AppSettings.turnTimerSeconds, this.compact = false});

  final int seconds;

  /// Tampilan bertumpuk untuk kolom tengah layar lebar.
  final bool compact;

  @override
  State<TurnTimer> createState() => TurnTimerState();
}

@visibleForTesting
class TurnTimerState extends State<TurnTimer> {
  /// Jam yang dipakai; bisa diganti saat pengujian.
  @visibleForTesting
  static DateTime Function() now = DateTime.now;

  Timer? _ticker;

  /// Sisa waktu saat dijeda / belum mulai.
  late Duration _left = Duration(seconds: widget.seconds);

  /// Batas waktu saat berjalan.
  DateTime? _deadline;
  bool _alarmed = false;

  bool get running => _deadline != null;

  Duration get left {
    final d = _deadline;
    if (d == null) return _left;
    final r = d.difference(now());
    return r.isNegative ? Duration.zero : r;
  }

  /// Detik yang ditampilkan (dibulatkan ke atas: 29,2 detik tampil 30).
  int get secondsLeft => (left.inMilliseconds + 999) ~/ 1000;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Tombol wasit: waktu kembali penuh dan langsung berjalan.
  void reset() {
    AppSettings.tap();
    setState(() {
      _alarmed = false;
      _deadline = now().add(Duration(seconds: widget.seconds));
    });
    _startTicker();
  }

  void togglePause() {
    AppSettings.tap();
    if (running) {
      setState(() {
        _left = left;
        _deadline = null;
      });
      _ticker?.cancel();
    } else if (secondsLeft > 0) {
      setState(() => _deadline = now().add(_left));
      _startTicker();
    } else {
      reset();
    }
  }

  void _startTicker() {
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 200), (_) => _tick());
  }

  void _tick() {
    if (!mounted) return;
    final s = secondsLeft;
    if (s <= 0) {
      _ticker?.cancel();
      setState(() {
        _left = Duration.zero;
        _deadline = null;
      });
      if (!_alarmed) {
        _alarmed = true;
        _alarm();
      }
      return;
    }
    if (s <= 5 && s != _lastBeep) {
      _lastBeep = s;
      HapticFeedback.selectionClick();
    }
    setState(() {});
  }

  int? _lastBeep;

  Future<void> _alarm() async {
    SystemSound.play(SystemSoundType.alert);
    for (var i = 0; i < 3; i++) {
      await HapticFeedback.vibrate();
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.dx;
    final s = secondsLeft;
    final over = s == 0;
    final started = running || _left.inSeconds < widget.seconds;
    final color = over
        ? const Color(0xFFD32F2F)
        : s <= 5
        ? const Color(0xFFE53935)
        : s <= 10
        ? const Color(0xFFE07A2E)
        : t.accentText;
    final label = over
        ? 'WAKTU HABIS'
        : running
        ? 'WAKTU LANGKAH'
        : started
        ? (widget.compact ? 'DIJEDA • KETUK ANGKA' : 'DIJEDA')
        : 'TEKAN RESET UNTUK MULAI';

    final ring = SizedBox(
      width: widget.compact ? 52 : 58,
      height: widget.compact ? 52 : 58,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: left.inMilliseconds / (widget.seconds * 1000),
            strokeWidth: 5,
            color: color,
            backgroundColor: t.line,
          ),
          Center(
            child: Text(
              '$s',
              key: const Key('turnTimerSeconds'),
              style: TextStyle(
                fontFamily: kDisplayFont,
                fontSize: widget.compact ? 24 : 28,
                fontWeight: FontWeight.w800,
                color: color,
                height: 1,
              ),
            ),
          ),
        ],
      ),
    );
    final caption = Text(
      label,
      maxLines: 2,
      style: TextStyle(
        color: over ? color : t.muted,
        fontSize: widget.compact ? 9 : 11,
        letterSpacing: 1.2,
        fontWeight: FontWeight.w700,
      ),
    );
    final pause = IconButton(
      tooltip: running ? 'Jeda' : 'Lanjut',
      onPressed: started && !over ? togglePause : null,
      icon: Icon(running ? Icons.pause : Icons.play_arrow),
    );
    final resetStyle = FilledButton.styleFrom(
      backgroundColor: over ? color : t.accent,
      foregroundColor: over ? Colors.white : t.onAccent,
      minimumSize: Size(0, widget.compact ? 40 : 48),
      padding: EdgeInsets.symmetric(horizontal: widget.compact ? 10 : 14),
    );
    final resetText = Text(
      'Reset ${widget.seconds}',
      maxLines: 1,
      style: TextStyle(fontWeight: FontWeight.w800, fontSize: widget.compact ? 15 : 16),
    );
    final resetBtn = widget.compact
        ? FilledButton(key: const Key('turnTimerReset'), onPressed: reset, style: resetStyle, child: resetText)
        : FilledButton.icon(
            key: const Key('turnTimerReset'),
            onPressed: reset,
            style: resetStyle,
            icon: const Icon(Icons.replay),
            label: resetText,
          );

    return Semantics(
      label: 'Hitung mundur $s detik',
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        padding: EdgeInsets.symmetric(horizontal: widget.compact ? 8 : 10, vertical: 8),
        decoration: BoxDecoration(
          color: over ? color.withValues(alpha: .14) : t.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: over ? color : t.line, width: over ? 2 : 1),
        ),
        child: widget.compact
            ? Row(
                children: [
                  // Layar lebar: ketuk angka untuk jeda / lanjut.
                  GestureDetector(onTap: started && !over ? togglePause : null, child: ring),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [caption, const SizedBox(height: 4), resetBtn],
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  ring,
                  const SizedBox(width: 10),
                  Expanded(child: caption),
                  pause,
                  resetBtn,
                ],
              ),
      ),
    );
  }
}
