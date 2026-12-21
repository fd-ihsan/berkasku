import 'package:flutter/material.dart';

import '../drive_sync.dart';
import '../reminders.dart';
import '../security.dart';
import '../storage.dart';
import '../updater.dart';
import '../vault.dart';
import '../widgets/common.dart';
import 'drive_screen.dart';
import 'pin_screens.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    required this.store,
    required this.sec,
    required this.vault,
    required this.drive,
    required this.updater,
    required this.reminders,
  });

  final Store store;
  final Security sec;
  final Vault vault;
  final DriveSync drive;
  final Updater updater;
  final Reminders reminders;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late Future<int> _bytes = widget.store.storageBytes();

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_refreshBytes);
  }

  @override
  void dispose() {
    widget.store.removeListener(_refreshBytes);
    super.dispose();
  }

  void _refreshBytes() {
    if (!mounted) return;
    setState(() => _bytes = widget.store.storageBytes());
  }

  Security get sec => widget.sec;

  Future<bool> _verify(String title) async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PinVerifyScreen(sec: sec, title: title)),
    );
    return ok == true;
  }

  Future<void> _createPin() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PinSetupScreen(sec: sec)),
    );
  }

  Future<void> _changePin() async {
    if (!await _verify('Masukkan PIN lama')) return;
    if (!mounted) return;
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PinSetupScreen(sec: sec, title: 'Ubah PIN')),
    );
    if (ok == true && mounted) snack(context, 'PIN diganti');
  }

  Future<void> _removePin() async {
    if (!await _verify('Masukkan PIN untuk menghapus')) return;
    if (!mounted) return;
    final ok = await confirmDialog(
      context,
      title: 'Hapus PIN?',
      message: 'Aplikasi akan terbuka tanpa PIN dan sidik jari ikut dimatikan.',
      yes: 'Hapus PIN',
      danger: true,
    );
    if (ok) await sec.removePin();
  }

  Future<void> _toggleBio(bool on) async {
    if (!on) {
      await sec.setBiometric(false);
      return;
    }
    final can = await sec.canUseBiometric();
    if (!can) {
      if (mounted) {
        snack(context, 'HP belum mendukung atau belum ada sidik jari yang terdaftar.');
      }
      return;
    }
    final ok = await sec.external(sec.authenticateBiometric);
    if (ok) await sec.setBiometric(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListenableBuilder(
        listenable: sec,
        builder: (context, _) => ListView(
          children: [
            const _Header('Keamanan'),
            if (!sec.hasPin)
              ListTile(
                leading: const Icon(Icons.pin_outlined),
                title: const Text('Buat PIN'),
                subtitle: const Text('Belum ada PIN. Disarankan diaktifkan.'),
                onTap: _createPin,
              )
            else ...[
              ListTile(
                leading: const Icon(Icons.check_circle_outline),
                title: const Text('PIN aktif'),
                subtitle: Text('Aplikasi terkunci jika ditinggalkan lebih dari ${sec.lockMinutes} menit.'),
              ),
              ListTile(
                leading: const Icon(Icons.timer_outlined),
                title: const Text('Kunci otomatis setelah'),
                trailing: DropdownButton<int>(
                  value: sec.lockMinutes,
                  underline: const SizedBox.shrink(),
                  items: [
                    for (final m in Security.lockChoices)
                      DropdownMenuItem(value: m, child: Text('$m menit')),
                  ],
                  onChanged: (v) {
                    if (v != null) sec.setLockMinutes(v);
                  },
                ),
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Ubah PIN'),
                onTap: _changePin,
              ),
              SwitchListTile(
                secondary: const Icon(Icons.fingerprint),
                title: const Text('Sidik jari / wajah'),
                subtitle: const Text('Buka aplikasi tanpa mengetik PIN.'),
                value: sec.biometricOn,
                onChanged: _toggleBio,
              ),
              ListTile(
                leading: const Icon(Icons.lock_open_outlined),
                title: const Text('Hapus PIN'),
                onTap: _removePin,
              ),
            ],
            SwitchListTile(
              secondary: const Icon(Icons.screenshot_outlined),
              title: const Text('Izinkan tangkapan layar'),
              subtitle: const Text('Mati = screenshot dan rekam layar diblokir. Nyalakan hanya saat perlu.'),
              value: sec.allowScreenshots,
              onChanged: (v) async {
                if (v) {
                  final ok = await confirmDialog(
                    context,
                    title: 'Izinkan tangkapan layar?',
                    message: 'Berkas dan password di layar bisa terekam, dan isi aplikasi bisa terlihat '
                        'di daftar aplikasi terbaru. Matikan lagi setelah selesai.',
                    yes: 'Izinkan',
                  );
                  if (!ok) return;
                }
                await sec.setAllowScreenshots(v);
              },
            ),
            const Divider(),
            const _Header('Pengingat'),
            SwitchListTile(
              secondary: const Icon(Icons.notifications_active_outlined),
              title: const Text('Pengingat masa berlaku'),
              subtitle: const Text('Notifikasi jam 08.00: 30, 7, 1 hari sebelum dan saat berakhir.'),
              value: sec.remindersOn,
              onChanged: (v) async {
                await sec.setRemindersOn(v);
                if (v) {
                  final ok = await widget.reminders.requestPermission();
                  if (!ok && mounted) {
                    snack(context, 'Izin notifikasi belum diberikan. Aktifkan di pengaturan HP.');
                  }
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.notification_add_outlined),
              title: const Text('Tes notifikasi'),
              onTap: () async {
                final err = await widget.reminders.showTest();
                if (err != null && mounted) snack(context, err);
              },
            ),
            const Divider(),
            const _Header('Penyimpanan'),
            FutureBuilder<int>(
              future: _bytes,
              builder: (context, snap) => ListTile(
                leading: const Icon(Icons.sd_storage_outlined),
                title: const Text('Terpakai di HP'),
                subtitle: Text(snap.hasData ? fmtBytes(snap.data!) : 'Menghitung...'),
              ),
            ),
            ListenableBuilder(
              listenable: widget.store,
              builder: (context, _) {
                final todo = widget.store.docs
                    .where((d) => !d.isPdf && !d.offloaded && d.ocr == null && d.pages.isNotEmpty)
                    .toList();
                return ListTile(
                  leading: const Icon(Icons.document_scanner_outlined),
                  title: const Text('Baca teks dari foto'),
                  subtitle: Text(
                    todo.isEmpty
                        ? 'Semua foto sudah dibaca. Isi berkas bisa dicari.'
                        : '${todo.length} berkas belum dibaca. Ketuk untuk memproses.',
                  ),
                  enabled: todo.isNotEmpty,
                  onTap: () async {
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
                              Expanded(child: Text('Membaca ${todo.length} berkas...')),
                            ],
                          ),
                        ),
                      ),
                    );
                    for (final d in todo) {
                      await widget.store.indexDoc(d);
                    }
                    if (mounted) {
                      Navigator.pop(context);
                      snack(context, 'Selesai. Coba cari kata dari isi berkas.');
                    }
                  },
                );
              },
            ),
            ListenableBuilder(
              listenable: widget.store,
              builder: (context, _) {
                final n = widget.store.docs.where(widget.store.canOffload).length;
                return ListTile(
                  leading: const Icon(Icons.cleaning_services_outlined),
                  title: const Text('Hemat ruang HP'),
                  subtitle: Text(
                    n == 0
                        ? 'Tidak ada berkas yang sudah di Drive dan bisa dihapus salinannya.'
                        : '$n berkas bisa dihapus dari HP. Tetap aman di Drive.',
                  ),
                  enabled: n > 0 && widget.drive.connected,
                  onTap: () async {
                    final ok = await confirmDialog(
                      context,
                      title: 'Hapus salinan di HP?',
                      message: '$n berkas dihapus dari HP, tetap ada di Google Drive. '
                          'Saat dibuka, berkas diunduh lagi (perlu internet).',
                      yes: 'Hapus salinan',
                    );
                    if (!ok) return;
                    for (final d in widget.store.docs.where(widget.store.canOffload).toList()) {
                      await widget.store.offload(d);
                    }
                    if (mounted) snack(context, 'Selesai. Ruang HP dihemat.');
                  },
                );
              },
            ),
            ListenableBuilder(
              listenable: widget.drive,
              builder: (context, _) => ListTile(
                leading: const Icon(Icons.cloud_outlined),
                title: const Text('Google Drive'),
                subtitle: Text(
                  !widget.drive.enabled
                      ? 'Belum terhubung'
                      : widget.drive.syncing
                          ? 'Menyinkronkan...'
                          : '${widget.drive.email ?? 'Perlu login ulang'} • ${widget.drive.pendingCount} menunggu',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DriveScreen(
                      drive: widget.drive,
                      store: widget.store,
                      sec: sec,
                      vault: widget.vault,
                    ),
                  ),
                ),
              ),
            ),
            const Divider(),
            const _Header('Tentang'),
            const ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('Berkasku'),
              subtitle: Text('Versi $kAppVersion'),
            ),
            ListenableBuilder(
              listenable: widget.updater,
              builder: (context, _) {
                final u = widget.updater;
                return ListTile(
                  leading: Icon(
                    u.hasUpdate ? Icons.system_update : Icons.check_circle_outline,
                    color: u.hasUpdate ? Theme.of(context).colorScheme.primary : null,
                  ),
                  title: Text(u.hasUpdate ? 'Versi ${u.latest} tersedia' : 'Pembaruan'),
                  subtitle: Text(
                    u.checking
                        ? 'Mengecek...'
                        : u.hasUpdate
                            ? 'Ketuk untuk membuka halaman unduhan.'
                            : (u.error ?? (u.checkedOnce ? 'Sudah versi terbaru.' : 'Ketuk untuk mengecek.')),
                  ),
                  trailing: u.checking
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : IconButton(icon: const Icon(Icons.refresh), onPressed: u.check),
                  onTap: u.hasUpdate ? u.openDownload : u.check,
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(
          text,
          style: TextStyle(
            color: Theme.of(context).colorScheme.primary,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
}
