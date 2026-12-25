import 'package:flutter/material.dart';

import '../models.dart';
import '../security.dart';
import '../storage.dart';
import '../widgets/category_editor.dart';
import '../widgets/common.dart';
import '../widgets/doc_card.dart';
import '../widgets/motion.dart';
import 'package:animations/animations.dart';
import 'add_doc_screen.dart';
import 'doc_view_screen.dart';
import '../drive_sync.dart';
import '../theme.dart';
import '../updater.dart';
import 'pin_screens.dart';

/// Kategori yang ditampilkan sebagai "kartu penting" di beranda.
const Set<String> _kWalletCategories = {'Identitas', 'Kendaraan'};

const SliverGridDelegate _kGridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
  crossAxisCount: 2,
  mainAxisSpacing: 10,
  crossAxisSpacing: 10,
  mainAxisExtent: 210,
);

class FilesTab extends StatefulWidget {
  const FilesTab({
    super.key,
    required this.store,
    required this.sec,
    required this.updater,
    required this.drive,
  });

  final Store store;
  final Security sec;
  final Updater updater;
  final DriveSync drive;

  @override
  State<FilesTab> createState() => FilesTabState();
}

class FilesTabState extends State<FilesTab> {
  final TextEditingController _search = TextEditingController();
  String? _category;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool get _listMode => _search.text.trim().isNotEmpty || _category != null;

  /// Kembali ke menu utama berkas (keluar dari kategori / hasil cari).
  void backToMain() {
    setState(() {
      _category = null;
      _search.clear();
    });
  }

  void _openProfiles() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => _ProfileSheet(store: widget.store),
    );
  }

  Future<void> _open(Doc d) async {
    if (d.offloaded) {
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const PopScope(
          canPop: false,
          child: AlertDialog(
            content: Row(
              children: [
                SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
                SizedBox(width: 16),
                Expanded(child: Text('Mengambil dari Google Drive...')),
              ],
            ),
          ),
        ),
      );
      final err = await widget.drive.fetchDoc(d);
      if (!mounted) return;
      Navigator.pop(context);
      if (err != null) {
        snack(context, err);
        return;
      }
    }
    if (!mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DocViewScreen(store: widget.store, docId: d.id, sec: widget.sec),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([widget.store, widget.sec, widget.updater, widget.drive]),
      builder: (context, _) {
        final store = widget.store;
        final name = store.currentProfile.name;
        final total = store.docCount(store.currentProfileId);
        return PopScope(
          canPop: !_listMode,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop) backToMain();
          },
          child: Scaffold(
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
                      radius: 17,
                      backgroundColor: kGold,
                      child: Text(
                        name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
                        style: const TextStyle(
                          color: kNavy900,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '$total berkas',
                            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.arrow_drop_down),
                  ],
                ),
              ),
            ),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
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
                    filled: true,
                    fillColor: scheme.surfaceContainerHigh,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              Expanded(child: _listMode ? _listBody(store) : _dashboard(store, total)),
            ],
          ),
          floatingActionButton: OpenContainer<bool>(
            transitionDuration: kMotionSlow,
            transitionType: ContainerTransitionType.fadeThrough,
            tappable: false,
            closedElevation: 6,
            closedColor: Theme.of(context).colorScheme.secondaryContainer,
            closedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            openBuilder: (_, __) => AddDocScreen(
              store: widget.store,
              sec: widget.sec,
              initialCategory: _category,
            ),
            closedBuilder: (_, open) => Pressable(
              child: SizedBox(
                height: 56,
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: open,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, color: Theme.of(context).colorScheme.onSecondaryContainer),
                        const SizedBox(width: 10),
                        Text(
                          'Tambah',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.onSecondaryContainer,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        );
      },
    );
  }

  // ---------- Mode daftar (hasil cari / filter kategori) ----------

  Widget _listBody(Store store) {
    final docs = store.search(_search.text, _category);
    return Column(
      children: [
        if (_category != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 16, 4),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Kembali',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: backToMain,
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: categoryColor(_category!),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(categoryIcon(_category!), color: Colors.white, size: 18),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${_category!} (${docs.length})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                if (customCategories.any((c) => c.name == _category))
                  PopupMenuButton<String>(
                    tooltip: 'Ubah kategori',
                    onSelected: (v) => _categoryAction(v, _category!),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Ubah kategori')),
                      PopupMenuItem(value: 'delete', child: Text('Hapus kategori')),
                    ],
                  ),
                _viewToggle(),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Hasil cari (${docs.length})',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                _viewToggle(),
              ],
            ),
          ),
        Expanded(
          child: docs.isEmpty
              ? _message(
                  Icons.search_off,
                  (_category != null && _search.text.trim().isEmpty)
                      ? 'Belum ada berkas di kategori ini.\nTekan "Tambah" untuk menambah.'
                      : 'Tidak ada berkas yang cocok.',
                )
              : widget.sec.gridView
                  ? GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      gridDelegate: _kGridDelegate,
                      itemCount: docs.length,
                      itemBuilder: (context, i) => StaggerIn(
                        key: ValueKey('g${docs[i].id}'),
                        index: i,
                        child: DocGridItem(
                            doc: docs[i], store: store, onTap: () => _open(docs[i])),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(bottom: 96, top: 4),
                      itemCount: docs.length,
                      itemBuilder: (context, i) => StaggerIn(
                        key: ValueKey(docs[i].id),
                        index: i,
                        child: DocTile(doc: docs[i], store: store, onTap: () => _open(docs[i])),
                      ),
                    ),
        ),
      ],
    );
  }

  // ---------- Mode beranda ----------

  Widget _dashboard(Store store, int total) {
    final scheme = Theme.of(context).colorScheme;
    final all = store.search('', null);
    final cards = all.where((d) => _kWalletCategories.contains(d.category)).take(8).toList();
    final soonLimit = DateTime.now().add(const Duration(days: 60));
    final soon = all.where((d) => d.expiry != null && d.expiry!.isBefore(soonLimit)).toList()
      ..sort((a, b) => a.expiry!.compareTo(b.expiry!));
    final recent = all.take(5).toList();

    return ListView(
      padding: const EdgeInsets.only(bottom: 96),
      children: [
        if (widget.drive.enabled && !widget.drive.connected)
          StaggerIn(index: 0, child: _loginBanner(scheme)),
        if (widget.updater.hasUpdate) StaggerIn(index: 0, child: _updateBanner(scheme)),
        if (!widget.sec.hasPin) StaggerIn(index: 0, child: _pinBanner(scheme)),
        if (total == 0) StaggerIn(index: 1, child: _firstTimeCard(scheme)),
        if (cards.isNotEmpty) ...[
          _section('Kartu penting'),
          SizedBox(
            height: 160,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: cards.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, i) => StaggerIn(
                key: ValueKey(cards[i].id),
                index: i,
                child: DocCard(doc: cards[i], store: store, onTap: () => _open(cards[i])),
              ),
            ),
          ),
        ],
        if (soon.isNotEmpty) ...[
          _section('Segera berakhir'),
          _docBlock(soon.take(5).toList(), 's', store),
        ],
        _section('Kategori'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 2.2,
            children: [
              for (final e in allCategories().asMap().entries)
                StaggerIn(
                  key: ValueKey(e.value.name),
                  index: e.key,
                  child: _CategoryTile(
                    category: e.value,
                    count: all.where((d) => d.category == e.value.name).length,
                    onTap: () => setState(() => _category = e.value.name),
                    onLongPress: e.value.custom ? () => _categorySheet(e.value) : null,
                  ),
                ),
              StaggerIn(
                key: const ValueKey('+kategori'),
                index: allCategories().length,
                child: _AddCategoryTile(onTap: _newCategory),
              ),
            ],
          ),
        ),
        if (recent.isNotEmpty) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 8, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Terbaru',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                _viewToggle(),
              ],
            ),
          ),
          _docBlock(recent, 'r', store),
        ],
      ],
    );
  }

  /// Kumpulan berkas di beranda, mengikuti pilihan tampilan (daftar / kotak).
  Widget _docBlock(List<Doc> docs, String prefix, Store store) {
    if (widget.sec.gridView) {
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        gridDelegate: _kGridDelegate,
        itemCount: docs.length,
        itemBuilder: (context, i) => StaggerIn(
          key: ValueKey('$prefix-g${docs[i].id}'),
          index: i,
          child: DocGridItem(doc: docs[i], store: store, onTap: () => _open(docs[i])),
        ),
      );
    }
    return Column(
      children: [
        for (final e in docs.asMap().entries)
          StaggerIn(
            key: ValueKey('$prefix${e.value.id}'),
            index: e.key,
            child: DocTile(doc: e.value, store: store, onTap: () => _open(e.value)),
          ),
      ],
    );
  }

  Future<void> _newCategory() async {
    await showCategoryEditor(context, widget.store);
  }

  void _categorySheet(DocCategory c) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(c.icon, color: c.color),
              title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Ubah kategori'),
              onTap: () {
                Navigator.pop(ctx);
                _categoryAction('edit', c.name);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline),
              title: const Text('Hapus kategori'),
              onTap: () {
                Navigator.pop(ctx);
                _categoryAction('delete', c.name);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _categoryAction(String action, String name) async {
    final store = widget.store;
    final i = customCategories.indexWhere((c) => c.name == name);
    if (i < 0) return;
    if (action == 'edit') {
      final saved = await showCategoryEditor(context, store, existing: customCategories[i]);
      if (saved != null && mounted && _category == name) setState(() => _category = saved);
      return;
    }
    final n = store.categoryCount(name);
    final ok = await confirmDialog(
      context,
      title: 'Hapus kategori "$name"?',
      message: n == 0
          ? 'Kategori ini kosong.'
          : '$n berkas di dalamnya dipindah ke "Lainnya". Berkasnya tidak dihapus.',
      yes: 'Hapus kategori',
      danger: true,
    );
    if (!ok) return;
    await store.deleteCategory(name);
    if (mounted && _category == name) setState(() => _category = null);
  }

  /// Tombol ganti tampilan: daftar ke bawah <-> 2 kotak per baris.
  Widget _viewToggle() {
    final grid = widget.sec.gridView;
    return IconButton(
      tooltip: grid ? 'Tampilan daftar' : 'Tampilan 2 kotak per baris',
      icon: Icon(grid ? Icons.view_list : Icons.grid_view),
      onPressed: () => widget.sec.setGridView(!grid),
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
        child: Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      );

  Widget _message(IconData icon, String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 60, color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 12),
              Text(text, textAlign: TextAlign.center),
            ],
          ),
        ),
      );

  Widget _firstTimeCard(ColorScheme scheme) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Icon(Icons.document_scanner_outlined, size: 40, color: scheme.onPrimaryContainer),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              'Belum ada berkas. Tekan "Tambah" lalu pilih Scan untuk memotret KTP, '
              'KK, atau berkas lain.',
              style: TextStyle(color: scheme.onPrimaryContainer),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loginBanner(ColorScheme scheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        elevation: 0,
        color: scheme.errorContainer,
        child: ListTile(
          leading: Icon(Icons.cloud_off_outlined, color: scheme.onErrorContainer),
          title: Text(
            'Login Google perlu diulang',
            style: TextStyle(fontWeight: FontWeight.w600, color: scheme.onErrorContainer),
          ),
          subtitle: Text(
            'Berkas baru belum terunggah ke Drive. Ketuk untuk login.',
            style: TextStyle(color: scheme.onErrorContainer),
          ),
          onTap: widget.drive.signIn,
        ),
      ),
    );
  }

  Widget _updateBanner(ColorScheme scheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Card(
        elevation: 0,
        color: scheme.tertiaryContainer,
        child: ListTile(
          leading: Icon(Icons.system_update, color: scheme.onTertiaryContainer),
          title: Text(
            'Versi ${widget.updater.latest} tersedia',
            style: TextStyle(fontWeight: FontWeight.w600, color: scheme.onTertiaryContainer),
          ),
          subtitle: Text('Ketuk untuk membuka halaman unduhan.',
              style: TextStyle(color: scheme.onTertiaryContainer)),
          onTap: widget.updater.openDownload,
        ),
      ),
    );
  }

  Widget _pinBanner(ColorScheme scheme) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(18),
      ),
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
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.count,
    required this.onTap,
    this.onLongPress,
  });

  final DocCategory category;
  final int count;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = category.color;
    return Pressable(
      child: Material(
      color: c.withAlpha(34),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(12)),
                child: Icon(category.icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '$count berkas',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _AddCategoryTile extends StatelessWidget {
  const _AddCategoryTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Pressable(
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: scheme.outline, width: 1.2),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.add, color: scheme.primary),
                const SizedBox(width: 6),
                Text(
                  'Kategori',
                  style: TextStyle(fontWeight: FontWeight.w600, color: scheme.primary),
                ),
              ],
            ),
          ),
        ),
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
