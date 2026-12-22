import 'package:flutter/material.dart';

import '../drive_sync.dart';
import '../security.dart';
import '../storage.dart';
import '../vault.dart';
import '../widgets/common.dart';
import 'pin_screens.dart';

class DriveScreen extends StatefulWidget {
  const DriveScreen({
    super.key,
    required this.drive,
    required this.store,
    required this.sec,
    required this.vault,
  });

  final DriveSync drive;
  final Store store;
  final Security sec;
  final Vault vault;

  @override
  State<DriveScreen> createState() => _DriveScreenState();
}

class _DriveScreenState extends State<DriveScreen> {
  bool _busy = false;

  DriveSync get drive => widget.drive;

  Future<bool> _pin(String title) async {
    if (!widget.sec.hasPin) return true;
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PinVerifyScreen(sec: widget.sec, title: title)),
    );
    return ok == true;
  }

  Future<String?> _askPass(String title, String hint, {bool confirm = false}) {
    final a = TextEditingController();
    final b = TextEditingController();
    String? err;
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(hint, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 12),
              TextField(
                controller: a,
                obscureText: true,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Kata sandi cadangan'),
              ),
              if (confirm)
                TextField(
                  controller: b,
                  obscureText: true,
                  decoration: InputDecoration(labelText: 'Ulangi kata sandi', errorText: err),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            FilledButton(
              onPressed: () {
                if (a.text.length < 6) {
                  setS(() => err = null);
                  snack(ctx, 'Minimal 6 karakter');
                  return;
                }
                if (confirm && a.text != b.text) {
                  setS(() => err = 'Tidak sama');
                  return;
                }
                Navigator.pop(ctx, a.text);
              },
              child: const Text('Lanjut'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _run(Future<void> Function() job) async {
    setState(() => _busy = true);
    try {
      await job();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect() async {
    await _run(() async {
      final ok = await drive.signIn();
      if (!mounted) return;
      if (ok) snack(context, 'Terhubung. Berkas mulai diunggah.');
    });
  }

  Future<void> _disconnect() async {
    final ok = await confirmDialog(
      context,
      title: 'Putuskan Google Drive?',
      message: 'Berkas di HP dan di Drive tidak dihapus. Anda akan diminta login Google lagi '
          '(misalnya untuk ganti akun).',
      yes: 'Putuskan',
    );
    if (ok) await drive.signOut();
  }

  Future<void> _restoreFiles() async {
    await _run(() async {
      final msg = await drive.restoreFiles();
      if (mounted) snack(context, msg);
    });
  }

  Future<void> _backupVault() async {
    if (!widget.vault.ready) {
      snack(context, 'Brankas password belum siap.');
      return;
    }
    if (!await _pin('Masukkan PIN untuk mencadangkan password')) return;
    if (!mounted) return;
    final pass = await _askPass(
      'Cadangkan password',
      'Buat kata sandi cadangan. Tanpa kata sandi ini, cadangan tidak bisa dibuka, '
          'dan tidak bisa dipulihkan jika lupa. Catat di tempat aman.',
      confirm: true,
    );
    if (pass == null || !mounted) return;
    await _run(() async {
      try {
        _wait('Mengenkripsi...');
        final data = await widget.vault.exportEncrypted(pass);
        await drive.uploadVaultBackup(data);
        if (mounted) {
          Navigator.pop(context);
          snack(context, 'Password tercadang di Drive.');
        }
      } catch (e) {
        if (mounted) {
          Navigator.pop(context);
          snack(context, drive.explain(e));
        }
      }
    });
  }

  Future<void> _restoreVault() async {
    if (!widget.vault.ready) {
      snack(context, 'Brankas password belum siap.');
      return;
    }
    if (!await _pin('Masukkan PIN untuk memulihkan password')) return;
    if (!mounted) return;
    final pass = await _askPass(
      'Pulihkan password',
      'Masukkan kata sandi cadangan yang dibuat saat mencadangkan. '
          'Pulihkan berkas dulu agar profilnya ikut ada.',
    );
    if (pass == null || !mounted) return;
    await _run(() async {
      try {
        _wait('Mengambil cadangan...');
        final data = await drive.downloadVaultBackup();
        if (data == null) {
          if (mounted) {
            Navigator.pop(context);
            snack(context, 'Belum ada cadangan password di Drive.');
          }
          return;
        }
        final r = await widget.vault.importEncrypted(
          data,
          pass,
          widget.store.profiles.map((e) => e.id).toSet(),
        );
        if (mounted) {
          Navigator.pop(context);
          snack(
            context,
            '${r.added} password dipulihkan'
            '${r.skippedNoProfile > 0 ? ', ${r.skippedNoProfile} dilewati (profil tidak ada)' : ''}.',
          );
        }
      } on FormatException catch (e) {
        if (mounted) {
          Navigator.pop(context);
          snack(context, e.message);
        }
      } catch (e) {
        if (mounted) {
          Navigator.pop(context);
          snack(context, drive.explain(e));
        }
      }
    });
  }

  void _wait(String text) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(
          content: Row(
            children: [
              const SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
              const SizedBox(width: 16),
              Expanded(child: Text(text)),
            ],
          ),
        ),
      ),
    );
  }

  String _statusText() {
    if (drive.syncing) return 'Menyinkronkan...';
    final n = drive.pendingCount;
    final t = drive.lastSync;
    final last = t == null ? 'belum pernah' : '${fmtDate(t)} ${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    return n == 0 ? 'Semua sudah tersimpan. Terakhir: $last' : '$n menunggu diunggah. Terakhir: $last';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Google Drive')),
      body: ListenableBuilder(
        listenable: drive,
        builder: (context, _) {
          if (!drive.enabled) {
            return ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Icon(Icons.cloud_sync_outlined, size: 64, color: scheme.primary),
                const SizedBox(height: 16),
                Text('Cadangkan ke Google Drive Anda',
                    textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 12),
                const Text(
                  '• Berkas masuk ke Drive Anda sendiri, rapi di folder Berkasku / Profil / Kategori.\n'
                  '• Aplikasi hanya bisa melihat file yang dibuatnya sendiri.\n'
                  '• Foto yang diambil saat offline antre dan terunggah otomatis saat ada internet.\n'
                  '• Berkas tidak dienkripsi di Drive agar bisa dicari dari laptop. Password tetap dienkripsi.\n'
                  '• Login Google wajib agar data tetap aman jika HP hilang atau PIN lupa.',
                ),
                if (drive.error != null) ...[
                  const SizedBox(height: 12),
                  Text(drive.error!, style: TextStyle(color: scheme.error)),
                ],
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _busy ? null : _connect,
                  icon: const Icon(Icons.login),
                  label: const Text('Hubungkan Google Drive'),
                ),
              ],
            );
          }
          return ListView(
            children: [
              ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: Text(drive.email ?? 'Perlu login ulang'),
                subtitle: Text(_statusText()),
              ),
              if (drive.error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text(drive.error!, style: TextStyle(color: scheme.error)),
                ),
              if (!drive.connected)
                ListTile(
                  leading: const Icon(Icons.login),
                  title: const Text('Login ulang'),
                  onTap: _busy ? null : _connect,
                ),
              ListTile(
                leading: drive.syncing
                    ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))
                    : const Icon(Icons.sync),
                title: const Text('Sinkronkan sekarang'),
                onTap: (_busy || drive.syncing || !drive.connected) ? null : drive.syncNow,
              ),
              const Divider(),
              ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: const Text('Pulihkan berkas dari Drive'),
                subtitle: const Text('Untuk HP baru atau setelah pasang ulang.'),
                onTap: (_busy || drive.syncing || !drive.connected) ? null : _restoreFiles,
              ),
              ListTile(
                leading: const Icon(Icons.key_outlined),
                title: const Text('Cadangkan password ke Drive'),
                subtitle: const Text('Dienkripsi dengan kata sandi cadangan buatan Anda.'),
                onTap: (_busy || !drive.connected) ? null : _backupVault,
              ),
              ListTile(
                leading: const Icon(Icons.key_off_outlined),
                title: const Text('Pulihkan password dari Drive'),
                onTap: (_busy || !drive.connected) ? null : _restoreVault,
              ),
              const Divider(),
              ListTile(
                leading: Icon(Icons.link_off, color: scheme.error),
                title: Text('Putuskan Google Drive', style: TextStyle(color: scheme.error)),
                onTap: _busy ? null : _disconnect,
              ),
            ],
          );
        },
      ),
    );
  }
}
