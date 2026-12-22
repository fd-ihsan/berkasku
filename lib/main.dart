import 'package:flutter/material.dart';

import 'drive_sync.dart';
import 'screens/lock_screen.dart';
import 'screens/login_screen.dart';
import 'screens/pin_screens.dart';
import 'screens/shell.dart';
import 'reminders.dart';
import 'security.dart';
import 'storage.dart';
import 'theme.dart';
import 'updater.dart';
import 'vault.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = Store();
  final sec = Security();
  final vault = Vault();
  await Future.wait([store.load(), sec.load(), vault.load()]);
  // Profil yang dihapus: data password-nya ikut dibersihkan.
  store.addListener(() {
    vault.pruneProfiles(store.profiles.map((e) => e.id).toSet());
  });
  final drive = DriveSync(store, sec);
  await drive.load();
  final backup = VaultAutoBackup(vault, drive, sec);
  final updater = Updater()..checkSoon();
  final reminders = Reminders(store, sec);
  await reminders.init();
  if (sec.remindersOn && !sec.notifAsked) {
    // Minta izin notifikasi sekali, setelah layar tampil.
    Future<void>.delayed(const Duration(seconds: 4), () async {
      await sec.markNotifAsked();
      await reminders.requestPermission();
    });
  }
  runApp(BerkaskuApp(
    store: store,
    sec: sec,
    vault: vault,
    drive: drive,
    backup: backup,
    updater: updater,
    reminders: reminders,
  ));
}

class BerkaskuApp extends StatelessWidget {
  const BerkaskuApp({
    super.key,
    required this.store,
    required this.sec,
    required this.vault,
    required this.drive,
    required this.backup,
    required this.updater,
    required this.reminders,
  });

  final Store store;
  final Security sec;
  final Vault vault;
  final DriveSync drive;
  final VaultAutoBackup backup;
  final Updater updater;
  final Reminders reminders;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Berkasku',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      themeMode: ThemeMode.light,
      // Ukuran huruf tidak mengikuti pengaturan HP agar tampilan tetap rapi.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
        child: child!,
      ),
      home: AppGate(
        store: store,
        sec: sec,
        vault: vault,
        drive: drive,
        backup: backup,
        updater: updater,
        reminders: reminders,
      ),
    );
  }
}

/// Mengatur layar awal: sambutan, kunci PIN, atau beranda.
class AppGate extends StatefulWidget {
  const AppGate({
    super.key,
    required this.store,
    required this.sec,
    required this.vault,
    required this.drive,
    required this.backup,
    required this.updater,
    required this.reminders,
  });

  final Store store;
  final Security sec;
  final Vault vault;
  final DriveSync drive;
  final VaultAutoBackup backup;
  final Updater updater;
  final Reminders reminders;

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> with WidgetsBindingObserver {
  late bool _unlocked = !widget.sec.hasPin;
  DateTime? _pausedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _pausedAt = widget.sec.externalActive ? null : DateTime.now();
      widget.backup.flush();
    } else if (state == AppLifecycleState.resumed) {
      widget.drive.scheduleSync(delay: const Duration(seconds: 2));
      final t = _pausedAt;
      _pausedAt = null;
      if (t != null &&
          widget.sec.hasPin &&
          _unlocked &&
          DateTime.now().difference(t) > widget.sec.lockAfter) {
        setState(() => _unlocked = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.sec, widget.drive]),
      builder: (context, _) {
        final sec = widget.sec;
        if (sec.hasPin && !_unlocked) {
          return LockScreen(
            sec: sec,
            onUnlocked: () => setState(() => _unlocked = true),
          );
        }
        // Login Google wajib: data selalu punya salinan di Drive.
        if (!widget.drive.enabled || widget.drive.initialPending) {
          return GoogleLoginScreen(
            drive: widget.drive,
            store: widget.store,
            vault: widget.vault,
            sec: sec,
          );
        }
        if (!sec.hasPin && !sec.setupSeen) {
          return WelcomeScreen(sec: sec);
        }
        if (!sec.hasVaultPass) {
          return VaultPassSetupScreen(sec: sec, onDone: widget.backup.markDirty);
        }
        return MainShell(
          store: widget.store,
          sec: sec,
          vault: widget.vault,
          drive: widget.drive,
          updater: widget.updater,
          reminders: widget.reminders,
        );
      },
    );
  }
}
