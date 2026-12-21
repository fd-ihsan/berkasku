import 'package:flutter/material.dart';

import 'drive_sync.dart';
import 'screens/lock_screen.dart';
import 'screens/pin_screens.dart';
import 'screens/shell.dart';
import 'reminders.dart';
import 'security.dart';
import 'storage.dart';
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
  Widget build(BuildContext context) {
    const seed = Color(0xFF2F6FED);
    return MaterialApp(
      title: 'Berkasku',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
      ),
      themeMode: ThemeMode.system,
      home: AppGate(store: store, sec: sec, vault: vault, drive: drive, updater: updater, reminders: reminders),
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
      listenable: widget.sec,
      builder: (context, _) {
        final sec = widget.sec;
        if (sec.hasPin && !_unlocked) {
          return LockScreen(
            sec: sec,
            onUnlocked: () => setState(() => _unlocked = true),
          );
        }
        if (!sec.hasPin && !sec.setupSeen) {
          return WelcomeScreen(sec: sec);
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
