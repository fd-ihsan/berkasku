import 'package:flutter/material.dart';

import '../models.dart';
import '../security.dart';
import '../storage.dart';
import '../widgets/common.dart';
import 'add_doc_screen.dart';
import 'doc_view_screen.dart';
import 'pin_screens.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.store, required this.sec});

  final Store store;
  final Security sec;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _search = TextEditingController();
  String? _category;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openProfiles() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _ProfileSheet(store: widget.store),
    );
  }

  Future<void> _add() async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddDocScreen(store: widget.store, sec: widget.sec),
      ),
    );
  }

  void _open(Doc d) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DocViewScreen(store: widget.store, docId: d.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([widget.store, widget.sec]),
      builder: (context, _) {
        final store = widget.store;
        final name = store.currentProfile.name;
        final docs = store.search(_search.text, _category);
        final total = store.docCount(store.currentProfileId);
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 12,
            title: InkWell(
              borderRadius: BorderRadius.circular(24),
              onTap: _openProfiles,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 16,
                      backgroundColor: scheme.primaryContainer,
                      child: Text(
                        name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                        style: TextStyle(color: scheme.onPrimaryContainer),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 17)),
                          Text('$total berkas',
                              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Pengaturan',
                icon: const Icon(Icons.settings_outlined),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SettingsScreen(store: widget.store, sec: widget.sec),
                  ),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              if (!widget.sec.hasPin) _pinBanner(scheme),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Cari berkas, label, catatan...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => setState(() => _search.clear()),
                          ),
                    isDense: true,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(28)),
                  ),
                ),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: const Text('Semua'),
                        selected: _category == null,
                        onSelected: (_) => setState(() => _category = null),
                      ),
                    ),
                    for (final c in kCategories)
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          avatar: Icon(c.icon, size: 18),
                          label: Text(c.name),
                          selected: _category == c.name,
                          onSelected: (_) => setState(
                              () => _category = _category == c.name ? null : c.name),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: docs.isEmpty
                    ? _empty(total == 0)
                    : ListView.builder(
                        padding: const EdgeInsets.only(bottom: 90, top: 4),
                        itemCount: docs.length,
                        itemBuilder: (context, i) => _DocTile(
                          doc: docs[i],
                          store: store,
                          onTap: () => _open(docs[i]),
                        ),
                      ),
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _add,
            icon: const Icon(Icons.add),
            label: const Text('Tambah'),
          ),
        );
      },
    );
  }

  Widget _pinBanner(ColorScheme scheme) {
    return Card(
      color: scheme.tertiaryContainer,
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
        child: Row(
          children: [
            Icon(Icons.shield_outlined, color: scheme.onTertiaryContainer),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Gunakan PIN agar data lebih aman.',
                style: TextStyle(color: scheme.onTertiaryContainer),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => PinSetupScreen(sec: widget.sec)),
              ),
              child: const Text('Buat PIN'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _empty(bool noDocsAtAll) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              noDocsAtAll ? Icons.folder_open_outlined : Icons.search_off,
              size: 64,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              noDocsAtAll
                  ? 'Belum ada berkas.\nTekan "Tambah" untuk mulai.'
                  : 'Tidak ada berkas yang cocok.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _DocTile extends StatelessWidget {
  const _DocTile({required this.doc, required this.store, required this.onTap});

  final Doc doc;
  final Store store;
  final VoidCallback onTap;

  Widget _leading(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget icon(IconData i) => Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            color: scheme.primaryContainer,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(i, color: scheme.onPrimaryContainer),
        );
    if (doc.isPdf || doc.pages.isEmpty) return icon(Icons.picture_as_pdf_outlined);
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Image.file(
        store.fileOf(doc.pages.first),
        width: 52,
        height: 52,
        fit: BoxFit.cover,
        cacheWidth: 156,
        errorBuilder: (_, __, ___) => icon(categoryIcon(doc.category)),
      ),
    );
  }

  Widget? _expiry(BuildContext context) {
    final e = doc.expiry;
    if (e == null) return null;
    final scheme = Theme.of(context).colorScheme;
    final days = e.difference(DateTime.now()).inDays;
    late final String text;
    Color bg = scheme.surfaceContainerHighest;
    Color fg = scheme.onSurfaceVariant;
    if (e.isBefore(DateTime.now())) {
      text = 'Kedaluwarsa';
      bg = scheme.errorContainer;
      fg = scheme.onErrorContainer;
    } else if (days <= 30) {
      text = '$days hari lagi';
      bg = scheme.tertiaryContainer;
      fg = scheme.onTertiaryContainer;
    } else {
      text = fmtDate(e);
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(text, style: TextStyle(fontSize: 12, color: fg)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sub = [
      doc.category,
      if (doc.isPdf) 'PDF' else '${doc.pages.length} hal',
      if (doc.tags.isNotEmpty) doc.tags.join(', '),
    ].join(' • ');
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: ListTile(
        onTap: onTap,
        leading: _leading(context),
        title: Text(doc.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: _expiry(context),
      ),
    );
  }
}

class _ProfileSheet extends StatelessWidget {
  const _ProfileSheet({required this.store});

  final Store store;

  Future<void> _add(BuildContext context) async {
    final name = await askText(context, title: 'Profil baru', label: 'Nama (mis. Istri, Ibu)');
    if (name == null || name.isEmpty) return;
    await store.addProfile(name);
    if (context.mounted) Navigator.pop(context);
  }

  Future<void> _rename(BuildContext context, Profile pr) async {
    final name = await askText(context, title: 'Ganti nama', initial: pr.name, label: 'Nama');
    if (name == null || name.isEmpty) return;
    await store.renameProfile(pr.id, name);
  }

  Future<void> _delete(BuildContext context, Profile pr) async {
    final n = store.docCount(pr.id);
    final ok = await confirmDialog(
      context,
      title: 'Hapus profil "${pr.name}"?',
      message: 'Semua berkas di profil ini ($n berkas) akan dihapus dari HP.',
      yes: 'Hapus',
      danger: true,
    );
    if (!ok) return;
    final done = await store.deleteProfile(pr.id);
    if (!done && context.mounted) snack(context, 'Profil terakhir tidak bisa dihapus');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => SafeArea(
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('Pilih profil', style: Theme.of(context).textTheme.titleMedium),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final pr in store.profiles)
                      ListTile(
                        leading: Icon(pr.id == store.currentProfileId
                            ? Icons.radio_button_checked
                            : Icons.radio_button_off),
                        title: Text(pr.name),
                        subtitle: Text('${store.docCount(pr.id)} berkas'),
                        onTap: () async {
                          await store.switchProfile(pr.id);
                          if (context.mounted) Navigator.pop(context);
                        },
                        trailing: PopupMenuButton<String>(
                          onSelected: (v) =>
                              v == 'rename' ? _rename(context, pr) : _delete(context, pr),
                          itemBuilder: (_) => const [
                            PopupMenuItem(value: 'rename', child: Text('Ganti nama')),
                            PopupMenuItem(value: 'delete', child: Text('Hapus')),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              ListTile(
                leading: const Icon(Icons.person_add_alt_1_outlined),
                title: const Text('Tambah profil'),
                onTap: () => _add(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
