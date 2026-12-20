import 'package:flutter/material.dart';

import '../security.dart';
import '../storage.dart';
import 'files_tab.dart';
import 'password_tab.dart';
import 'settings_screen.dart';

/// Kerangka utama: menu bawah Berkas | Password | Pengaturan.
class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.store, required this.sec});

  final Store store;
  final Security sec;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          FilesTab(store: widget.store, sec: widget.sec),
          const PasswordTab(),
          SettingsScreen(store: widget.store, sec: widget.sec),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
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
