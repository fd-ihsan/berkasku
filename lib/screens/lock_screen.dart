import 'dart:async';

import 'package:flutter/material.dart';

import '../security.dart';
import '../theme.dart';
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

  void _forgot() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lupa PIN?'),
        content: const Text(
          'PIN tidak bisa dipulihkan. Satu-satunya cara adalah menghapus data aplikasi '
          '(Pengaturan HP > Aplikasi > Berkasku > Penyimpanan > Hapus data).\n\n'
          'Berkas yang hanya ada di HP ikut terhapus. Berkas yang sudah tersinkron ke '
          'Google Drive tetap aman.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Mengerti')),
        ],
      ),
    );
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
