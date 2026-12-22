import 'package:flutter/material.dart';

import '../drive_sync.dart';
import '../reminders.dart';
import '../security.dart';
import '../storage.dart';
import '../updater.dart';
import '../vault.dart';
import 'files_tab.dart';
import 'password_tab.dart';
import 'settings_screen.dart';

/// Kerangka utama: menu bawah Berkas | Password | Pengaturan.
class MainShell extends StatefulWidget {
  const MainShell({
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
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;
  final GlobalKey<FilesTabState> _filesKey = GlobalKey<FilesTabState>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          FilesTab(
            key: _filesKey,
            store: widget.store,
            sec: widget.sec,
            updater: widget.updater,
            drive: widget.drive,
          ),
          PasswordTab(store: widget.store, sec: widget.sec, vault: widget.vault),
          SettingsScreen(
            store: widget.store,
            sec: widget.sec,
            vault: widget.vault,
            drive: widget.drive,
            updater: widget.updater,
            reminders: widget.reminders,
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) {
          // Tab Berkas ditekan lagi: kembali ke menu utama berkas.
          if (i == 0 && _index == 0) _filesKey.currentState?.backToMain();
          setState(() => _index = i);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(Icons.folder),
            label: 'Berkas',
          ),
          NavigationDestination(
            icon: Icon(Icons.key_outlined),
            selectedIcon: Icon(Icons.key),
            label: 'Password',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings),
            label: 'Pengaturan',
          ),
        ],
      ),
    );
  }
}
