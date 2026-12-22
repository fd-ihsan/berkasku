import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../drive_sync.dart';
import '../security.dart';
import '../storage.dart';
import '../theme.dart';
import '../vault.dart';
import '../widgets/common.dart';

/// Layar login Google yang wajib. Setelah masuk, berkas (dan password, jika
/// ada cadangannya) dipulihkan dari Google Drive sebelum aplikasi dipakai.
class GoogleLoginScreen extends StatefulWidget {
  const GoogleLoginScreen({
    super.key,
    required this.drive,
    required this.store,
    required this.vault,
    required this.sec,
  });

  final DriveSync drive;
  final Store store;
  final Vault vault;
  final Security sec;

  @override
  State<GoogleLoginScreen> createState() => _GoogleLoginScreenState();
}

class _GoogleLoginScreenState extends State<GoogleLoginScreen> {
  bool _busy = false;
  String _status = '';
  String? _error;

  DriveSync get drive => widget.drive;

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _error = null;
      _status = 'Membuka login Google...';
    });
    try {
      // Login sudah berhasil sebelumnya tapi pemulihan gagal: lanjutkan saja.
      if (!(drive.enabled && drive.initialPending)) {
        final ok = await drive.signIn(initial: true);
        if (!ok) {
          if (mounted) {
            setState(() {
              _busy = false;
              _error = drive.error ?? 'Login dibatalkan. Anda perlu login untuk memakai Berkasku.';
            });
          }
          return;
        }
      }
      if (!mounted) return;
      setState(() => _status = 'Memeriksa berkas di Google Drive...');
      final fresh = widget.store.docs.isEmpty && widget.vault.entries.isEmpty;
      await drive.restoreFiles(replaceEmptyDefault: fresh);
      if (drive.error != null) {
        if (mounted) {
          setState(() {
            _busy = false;
            _error = '${drive.error}\nPeriksa internet lalu coba lagi.';
          });
        }
        return;
      }
      if (!mounted) return;
      setState(() => _status = 'Memeriksa cadangan password...');
      if (widget.vault.ready && !widget.sec.hasVaultPass) {
        final data = await drive.downloadVaultBackup();
        if (data != null && mounted) await _restoreVault(data);
      }
      await drive.finishInitial();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = drive.explain(e);
        });
      }
    }
  }

  /// Minta kata sandi cadangan sampai benar, atau pengguna memilih mulai baru.
  Future<void> _restoreVault(Uint8List data) async {
    String? wrong;
    while (mounted) {
      final pass = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          final c = TextEditingController();
          return AlertDialog(
            title: const Text('Pulihkan password'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Ada cadangan password di Google Drive. Masukkan kata sandi cadangan '
                  'yang dulu Anda buat.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: c,
                  obscureText: true,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: 'Kata sandi cadangan',
                    errorText: wrong,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, ''),
                child: const Text('Lupa, mulai baru'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, c.text),
                child: const Text('Pulihkan'),
              ),
            ],
          );
        },
      );
      if (pass == null || !mounted) return;
      if (pass.isEmpty) {
        final ok = await confirmDialog(
          context,
          title: 'Mulai baru?',
          message: 'Password lama di Google Drive tidak bisa dibuka dan akan diganti '
              'dengan cadangan baru nanti.',
          yes: 'Mulai baru',
          danger: true,
        );
        if (ok) return;
        continue;
      }
      try {
        await widget.vault.importEncrypted(
          data,
          pass,
          widget.store.profiles.map((e) => e.id).toSet(),
        );
        await widget.sec.setVaultPass(pass);
        return;
      } on FormatException catch (e) {
        wrong = e.message;
      } catch (_) {
        wrong = 'Gagal membuka cadangan';
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return NavyBackdrop(
      child: Padding(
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
              'Masuk dengan Google',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            const Text(
              'Berkas Anda disimpan otomatis di Google Drive Anda sendiri. Jika HP hilang, '
              'rusak, atau PIN lupa, semua berkas tetap aman dan bisa dipulihkan.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            if (_busy) ...[
              const Center(child: CircularProgressIndicator()),
              const SizedBox(height: 16),
              Text(_status, textAlign: TextAlign.center),
            ] else ...[
              if (_error != null) ...[
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kGold),
                ),
                const SizedBox(height: 16),
              ],
              FilledButton.icon(
                onPressed: _start,
                icon: const Icon(Icons.login),
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text(drive.initialPending ? 'Coba lagi' : 'Masuk dengan Google'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Buat kata sandi cadangan password. Wajib, supaya password bisa dipulihkan
/// di HP baru. Cadangan terenkripsi diunggah otomatis ke Google Drive.
class VaultPassSetupScreen extends StatefulWidget {
  const VaultPassSetupScreen({super.key, required this.sec, required this.onDone});

  final Security sec;
  final VoidCallback onDone;

  @override
  State<VaultPassSetupScreen> createState() => _VaultPassSetupScreenState();
}

class _VaultPassSetupScreenState extends State<VaultPassSetupScreen> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_a.text.length < 6) {
      setState(() => _error = 'Minimal 6 karakter');
      return;
    }
    if (_a.text != _b.text) {
      setState(() => _error = 'Kata sandi tidak sama');
      return;
    }
    setState(() => _saving = true);
    await widget.sec.setVaultPass(_a.text);
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    return NavyBackdrop(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 24),
            const Icon(Icons.key, size: 56, color: kGold),
            const SizedBox(height: 16),
            Text(
              'Kata sandi cadangan password',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            const Text(
              'Password Anda dicadangkan otomatis ke Google Drive dalam keadaan terenkripsi. '
              'Kata sandi ini dibutuhkan untuk memulihkannya di HP baru atau setelah lupa PIN.\n\n'
              'Catat di tempat aman. Jika hilang, cadangan password tidak bisa dibuka.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _a,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Kata sandi cadangan'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _b,
              obscureText: true,
              decoration: InputDecoration(labelText: 'Ulangi kata sandi', errorText: _error),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 6),
                child: Text('Simpan'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
