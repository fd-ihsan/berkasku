import 'package:flutter/material.dart';

import '../security.dart';
import '../theme.dart';
import '../widgets/pin_pad.dart';

/// Layar sambutan pertama kali: tawarkan buat PIN (boleh dilewati).
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.sec});

  final Security sec;

  Future<void> _createPin(BuildContext context) async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PinSetupScreen(sec: sec)),
    );
    if (ok == true) await sec.markSetupSeen();
  }

  @override
  Widget build(BuildContext context) {
    return NavyBackdrop(
      child: Builder(
        builder: (context) {
          final scheme = Theme.of(context).colorScheme;
          return Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.asset('assets/images/logo.png', width: 104, height: 104),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Selamat datang di Berkasku',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                'Simpan KTP, KK, SIM, ijazah, STNK, surat tanah, dan berkas penting '
                'lainnya di satu tempat, rapi dan mudah dicari.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: 20),
              Card(
                color: scheme.secondaryContainer,
                child: const Padding(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(Icons.shield_outlined),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Disarankan pasang PIN agar data lebih aman. '
                          'Kalau tidak mau, boleh dilewati dan diaktifkan nanti.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: () => _createPin(context),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 6),
                  child: Text('Buat PIN (disarankan)'),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: sec.markSetupSeen,
                child: const Text('Lewati dulu'),
              ),
            ],
          ),
        );
        },
      ),
    );
  }
}

/// Buat PIN baru: isi dua kali. Menutup dengan `true` jika berhasil.
class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key, required this.sec, this.title = 'Buat PIN'});

  final Security sec;
  final String title;

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  String? _first;
  int _reset = 0;
  String? _error;

  Future<void> _onPin(String pin) async {
    if (_first == null) {
      setState(() {
        _first = pin;
        _reset++;
        _error = null;
      });
      return;
    }
    if (pin == _first) {
      await widget.sec.setPin(pin);
      if (mounted) Navigator.pop(context, true);
      return;
    }
    setState(() {
      _first = null;
      _reset++;
      _error = 'PIN tidak sama. Ulangi dari awal.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: SafeArea(
        child: PinPad(
          title: _first == null ? 'Buat PIN 6 angka' : 'Ulangi PIN',
          subtitle: _first == null
              ? 'Jangan sampai lupa. PIN tidak bisa dipulihkan.'
              : 'Masukkan PIN yang sama sekali lagi.',
          error: _error,
          resetToken: _reset,
          onComplete: _onPin,
        ),
      ),
    );
  }
}

/// Minta PIN saat ini. Menutup dengan `true` jika benar.
class PinVerifyScreen extends StatefulWidget {
  const PinVerifyScreen({super.key, required this.sec, required this.title});

  final Security sec;
  final String title;

  @override
  State<PinVerifyScreen> createState() => _PinVerifyScreenState();
}

class _PinVerifyScreenState extends State<PinVerifyScreen> {
  int _reset = 0;
  String? _error;

  Future<void> _onPin(String pin) async {
    final r = await widget.sec.verify(pin);
    if (!mounted) return;
    if (r == PinResult.ok) {
      Navigator.pop(context, true);
      return;
    }
    setState(() {
      _reset++;
      _error = r == PinResult.wrong
          ? 'PIN salah'
          : 'Terlalu banyak percobaan. Coba lagi beberapa saat.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verifikasi PIN')),
      body: SafeArea(
        child: PinPad(
          title: widget.title,
          error: _error,
          resetToken: _reset,
          onComplete: _onPin,
        ),
      ),
    );
  }
}
