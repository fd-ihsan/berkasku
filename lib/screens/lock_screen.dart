import 'dart:async';

import 'package:flutter/material.dart';

import '../reset.dart';
import '../security.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/pin_pad.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.sec, required this.onUnlocked});

  final Security sec;
  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  int _reset = 0;
  String? _error;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _syncTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.sec.biometricOn && widget.sec.lockRemaining == Duration.zero) {
        _bio();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _syncTimer() {
    _timer?.cancel();
    if (widget.sec.lockRemaining == Duration.zero) return;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (widget.sec.lockRemaining == Duration.zero) t.cancel();
      setState(() {});
    });
  }

  Future<void> _bio() async {
    final ok = await widget.sec.authenticateBiometric();
    if (ok && mounted) widget.onUnlocked();
  }

  Future<void> _onPin(String pin) async {
    final r = await widget.sec.verify(pin);
    if (!mounted) return;
    if (r == PinResult.ok) {
      widget.onUnlocked();
      return;
    }
    setState(() {
      _reset++;
      _error = r == PinResult.wrong ? 'PIN salah' : null;
    });
    _syncTimer();
  }

  Future<void> _forgot() async {
    final ok = await confirmDialog(
      context,
      title: 'Lupa PIN?',
      message: 'PIN tidak bisa dilihat kembali. Caranya: data aplikasi di HP ini dihapus, '
          'lalu Anda masuk lagi dengan Google dan berkas diunduh kembali dari Drive.\n\n'
          '• Berkas yang belum tersinkron (ikon HP) akan hilang.\n'
          '• Password dipulihkan dengan kata sandi cadangan.\n'
          '• Aplikasi akan menutup sendiri. Buka lagi setelahnya.',
      yes: 'Hapus data dan mulai ulang',
      danger: true,
    );
    if (!ok) return;
    await wipeLocalDataAndExit();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = widget.sec.lockRemaining;
    final locked = remaining > Duration.zero;
    final message = locked
        ? 'Terlalu banyak percobaan.\nCoba lagi dalam ${remaining.inSeconds + 1} detik.'
        : _error;
    return NavyBackdrop(
      child: Column(
        children: [
          Expanded(
            child: PinPad(
              title: 'Berkasku',
              subtitle: 'Masukkan PIN untuk membuka',
              error: message,
              resetToken: _reset,
              enabled: !locked,
              onComplete: _onPin,
              header: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Image.asset('assets/images/logo.png', width: 72, height: 72),
              ),
              bottomLeft: widget.sec.biometricOn
                  ? IconButton(
                      iconSize: 38,
                      color: Colors.white,
                      icon: const Icon(Icons.fingerprint),
                      onPressed: locked ? null : _bio,
                    )
                  : null,
            ),
          ),
          TextButton(onPressed: _forgot, child: const Text('Lupa PIN?')),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
