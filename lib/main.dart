import 'package:flutter/material.dart';

import 'screens/lock_screen.dart';
import 'screens/pin_screens.dart';
import 'screens/shell.dart';
import 'security.dart';
import 'storage.dart';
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
  runApp(BerkaskuApp(store: store, sec: sec, vault: vault));
}

class BerkaskuApp extends StatelessWidget {
  const BerkaskuApp({super.key, required this.store, required this.sec, required this.vault});

  final Store store;
  final Security sec;
  final Vault vault;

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
      home: AppGate(store: store, sec: sec, vault: vault),
    );
  }
}

/// Mengatur layar awal: sambutan, kunci PIN, atau beranda.
class AppGate extends StatefulWidget {
  const AppGate({super.key, required this.store, required this.sec, required this.vault});

  final Store store;
  final Security sec;
  final Vault vault;

  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> with WidgetsBindingObserver {
  static const Duration _lockAfter = Duration(seconds: 30);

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
      final t = _pausedAt;
      _pausedAt = null;
      if (t != null &&
          widget.sec.hasPin &&
          _unlocked &&
          DateTime.now().difference(t) > _lockAfter) {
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
        return MainShell(store: widget.store, sec: sec, vault: widget.vault);
      },
    );
  }
}
