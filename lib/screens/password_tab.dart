import 'package:flutter/material.dart';

import '../security.dart';
import '../storage.dart';
import '../vault.dart';
import '../widgets/common.dart';
import '../widgets/motion.dart';
import 'password_detail_screen.dart';
import 'password_edit_screen.dart';
import 'password_import_screen.dart';
import 'pin_screens.dart';

/// Tab Password. Wajib punya PIN, dan PIN diminta lagi setiap tab dibuka
/// setelah aplikasi ditinggalkan.
class PasswordTab extends StatefulWidget {
  const PasswordTab({super.key, required this.store, required this.sec, required this.vault});

  final Store store;
  final Security sec;
  final Vault vault;

  @override
  State<PasswordTab> createState() => _PasswordTabState();
}

class _PasswordTabState extends State<PasswordTab> with WidgetsBindingObserver {
  bool _open = false;
  final _search = TextEditingController();
  String _query = '';
  String? _group;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && !widget.sec.externalActive && _open) {
      setState(() => _open = false);
    }
  }

  Future<void> _unlock() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => PinVerifyScreen(sec: widget.sec, title: 'Masukkan PIN untuk membuka password'),
      ),
    );
    if (ok == true && mounted) setState(() => _open = true);
  }

  Future<void> _createPin() async {
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => PinSetupScreen(sec: widget.sec)),
    );
    if (ok == true && mounted) setState(() => _open = true);
  }

  void _add() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PasswordEditScreen(vault: widget.vault, profileId: widget.store.currentProfileId),
      ),
    );
  }

  void _import() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PasswordImportScreen(vault: widget.vault, profileId: widget.store.currentProfileId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([widget.sec, widget.vault, widget.store]),
      builder: (context, _) {
        if (widget.vault.loadError != null) {
          return _Message(
            icon: Icons.error_outline,
            title: 'Password tidak bisa dibuka',
            text: '${widget.vault.loadError}\n\nData lama tidak ditimpa. '
                'Jangan hapus data aplikasi jika masih ingin mencoba memulihkannya.',
          );
        }
        if (!widget.sec.hasPin) {
          return _Message(
            icon: Icons.lock_outline,
            title: 'Buat PIN dulu',
            text: 'Menu Password dilindungi PIN supaya aman jika HP dipinjam orang lain.',
            button: 'Buat PIN',
            onPressed: _createPin,
          );
        }
        if (!_open) {
          return _Message(
            icon: Icons.key_outlined,
            title: 'Password terkunci',
            text: 'Masukkan PIN untuk melihat password.',
            button: 'Buka dengan PIN',
            onPressed: _unlock,
          );
        }
        return _buildList(context);
      },
    );
  }

  Widget _buildList(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final pid = widget.store.currentProfileId;
    final items = widget.vault.search(pid, _query, _group);
    final total = widget.vault.countFor(pid);
    return Scaffold(
      appBar: AppBar(
        title: Text('Password · ${widget.store.currentProfile.name}'),
        actions: [
          IconButton(
            tooltip: 'Kunci',
            icon: const Icon(Icons.lock_outline),
            onPressed: () => setState(() => _open = false),
          ),
          PopupMenuButton<String>(
            onSelected: (v) {
              if (v == 'import') _import();
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'import', child: Text('Impor dari teks')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Cari nama, username, atau alamat',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          _search.clear();
                          _query = '';
                        }),
                      ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
                isDense: true,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: const Text('Semua'),
                    selected: _group == null,
                    onSelected: (_) => setState(() => _group = null),
                  ),
                ),
                for (final g in kPasswordGroups)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(g),
                      selected: _group == g,
                      onSelected: (_) => setState(() => _group = _group == g ? null : g),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        total == 0
                            ? 'Belum ada password.\nKetuk Tambah untuk menyimpan login pertama.'
                            : 'Tidak ada yang cocok.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 96),
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final e = items[i];
                      return StaggerIn(
                        key: ValueKey(e.id),
                        index: i,
                        child: _EntryTile(entry: e, vault: widget.vault),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({required this.entry, required this.vault});

  final PasswordEntry entry;
  final Vault vault;

  @override
  Widget build(BuildContext context) {
    final color = colorForText(entry.title);
    final letter = entry.title.isEmpty ? '?' : entry.title.characters.first.toUpperCase();
    return Pressable(
      child: ListTile(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PasswordDetailScreen(vault: vault, id: entry.id)),
        ),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          foregroundColor: color,
          child: Text(letter, style: const TextStyle(fontWeight: FontWeight.w700)),
        ),
        title: Text(entry.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          entry.username.isEmpty ? entry.group : entry.username,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (entry.favorite) const Icon(Icons.star, size: 18, color: Color(0xFFCA8A04)),
            IconButton(
              tooltip: 'Salin password',
              icon: const Icon(Icons.copy_outlined),
              onPressed: entry.password.isEmpty
                  ? null
                  : () => copySecret(context, entry.password, label: 'Password'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.text,
    this.button,
    this.onPressed,
  });

  final IconData icon;
  final String title;
  final String text;
  final String? button;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Password')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(color: scheme.primaryContainer, shape: BoxShape.circle),
                child: Icon(icon, size: 44, color: scheme.onPrimaryContainer),
              ),
              const SizedBox(height: 20),
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              if (button != null) ...[
                const SizedBox(height: 24),
                Pressable(child: FilledButton(onPressed: onPressed, child: Text(button!))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
