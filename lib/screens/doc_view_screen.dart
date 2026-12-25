import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../models.dart';
import '../security.dart';
import '../share_helper.dart';
import '../storage.dart';
import '../widgets/common.dart';
import '../widgets/doc_card.dart';
import '../widgets/media_helpers.dart';
import '../widgets/meta_fields.dart';
import '../widgets/page_sources.dart';
import 'add_pages_screen.dart';

class DocViewScreen extends StatefulWidget {
  const DocViewScreen({
    super.key,
    required this.store,
    required this.docId,
    required this.sec,
  });

  final Store store;
  final String docId;
  final Security sec;

  @override
  State<DocViewScreen> createState() => _DocViewScreenState();
}

class _DocViewScreenState extends State<DocViewScreen> {
  int _page = 0;

  Store get store => widget.store;

  Future<void> _delete(Doc doc) async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus berkas?',
      message: '"${doc.title}" akan dihapus dari HP ini.',
      yes: 'Hapus',
      danger: true,
    );
    if (!ok) return;
    await store.deleteDoc(doc);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _offload(Doc doc) async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus salinan di HP?',
      message: 'Berkas tetap aman di Google Drive dan diunduh lagi saat dibuka.',
      yes: 'Hapus salinan',
    );
    if (!ok) return;
    await store.offload(doc);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _share(Doc doc) async {
    final kind = await pickShareKind(context, doc);
    if (kind == null || !mounted) return;
    await shareDoc(context, store: store, sec: widget.sec, doc: doc, kind: kind, page: _page);
  }

  Future<void> _editPage(Doc doc) async {
    final index = _page.clamp(0, doc.pages.length - 1).toInt();
    final src = store.fileOf(doc.pages[index]).path;
    final out = await widget.sec.external(() => cropImagePath(src));
    if (out == null || !mounted) return;
    await store.replacePage(doc, index, out);
    if (mounted) snack(context, 'Halaman ${index + 1} diperbarui');
  }

  Future<void> _rotate(Doc doc) async {
    final index = _page.clamp(0, doc.pages.length - 1).toInt();
    final ok = await store.rotatePage(doc, index);
    if (!ok && mounted) snack(context, 'Gagal memutar gambar');
  }

  Future<void> _addPages(Doc doc) async {
    final src = await showModalBottomSheet<PageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.document_scanner_outlined),
              title: const Text('Scan'),
              onTap: () => Navigator.pop(ctx, PageSource.scan),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Galeri'),
              onTap: () => Navigator.pop(ctx, PageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Foto biasa (tanpa scan)'),
              onTap: () => Navigator.pop(ctx, PageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.picture_as_pdf_outlined),
              title: const Text('PDF (diubah jadi gambar)'),
              onTap: () => Navigator.pop(ctx, PageSource.pdf),
            ),
          ],
        ),
      ),
    );
    if (src == null || !mounted) return;
    final ok = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddPagesScreen(
          store: store,
          sec: widget.sec,
          docId: doc.id,
          source: src,
        ),
      ),
    );
    if (ok == true && mounted) {
      _page = 0;
      snack(context, 'Halaman ditambahkan');
    }
  }

  Future<void> _removePage(Doc doc) async {
    if (doc.pages.length <= 1) {
      snack(context, 'Berkas harus punya minimal 1 halaman. Hapus berkasnya jika tidak diperlukan.');
      return;
    }
    final index = _page.clamp(0, doc.pages.length - 1).toInt();
    final ok = await confirmDialog(
      context,
      title: 'Hapus halaman ${index + 1}?',
      message: 'Halaman ini dihapus dari HP dan dari Google Drive.',
      yes: 'Hapus',
      danger: true,
    );
    if (!ok) return;
    final done = await store.removePage(doc, index);
    if (done && mounted) {
      _page = 0;
      snack(context, 'Halaman dihapus');
    }
  }

  void _info(Doc doc) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(doc.title, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 12),
              _row(Icons.folder_outlined, 'Kategori', doc.category),
              if (doc.tags.isNotEmpty) _row(Icons.sell_outlined, 'Label', doc.tags.join(', ')),
              if (doc.expiry != null)
                _row(Icons.event_outlined, 'Berlaku s/d', fmtDate(doc.expiry!)),
              _row(Icons.description_outlined, 'Isi',
                  doc.isPdf ? 'PDF' : '${doc.pages.length} halaman foto'),
              _row(Icons.access_time, 'Dibuat', fmtDate(doc.createdAt)),
              _row(Icons.cloud_sync_outlined, 'Simpan', syncStatusText(doc)),
              if (doc.note.isNotEmpty) _row(Icons.notes_outlined, 'Catatan', doc.note),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20),
            const SizedBox(width: 10),
            SizedBox(width: 84, child: Text(label)),
            Expanded(child: Text(value)),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final doc = store.docById(widget.docId);
        if (doc == null) return const Scaffold(body: SizedBox.shrink());
        return Scaffold(
          appBar: AppBar(
            title: Text(doc.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: 'Bagikan',
                icon: const Icon(Icons.share_outlined),
                onPressed: () => _share(doc),
              ),
              IconButton(
                tooltip: 'Detail',
                icon: const Icon(Icons.info_outline),
                onPressed: () => _info(doc),
              ),
              PopupMenuButton<String>(
                onSelected: (v) {
                  if (v == 'edit') {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EditDocScreen(store: store, doc: doc),
                      ),
                    );
                  } else if (v == 'offload') {
                    _offload(doc);
                  } else {
                    _delete(doc);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Ubah data')),
                  if (store.canOffload(doc))
                    const PopupMenuItem(value: 'offload', child: Text('Hapus salinan di HP')),
                  const PopupMenuItem(value: 'delete', child: Text('Hapus')),
                ],
              ),
            ],
          ),
          bottomNavigationBar: doc.isPdf
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                    child: Row(
                      children: [
                        _BarButton(Icons.rotate_right, 'Putar 90°', () => _rotate(doc)),
                        _BarButton(Icons.crop, 'Potong', () => _editPage(doc)),
                        _BarButton(Icons.add_photo_alternate_outlined, 'Tambah hal.',
                            () => _addPages(doc)),
                        _BarButton(Icons.delete_outline, 'Hapus hal.', () => _removePage(doc)),
                      ],
                    ),
                  ),
                ),
          body: doc.isPdf
              ? _PdfBody(key: ValueKey(doc.id), file: store.fileOf(doc.pages.first))
              : _ImagePages(
                  key: ValueKey('${doc.id}-${doc.pages.length}'),
                  version: doc.updatedAt.millisecondsSinceEpoch,
                  files: [for (final r in doc.pages) store.fileOf(r)],
                  onPage: (i) => _page = i,
                ),
        );
      },
    );
  }
}

class _BarButton extends StatelessWidget {
  const _BarButton(this.icon, this.label, this.onTap);

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(fontSize: 12, color: color)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImagePages extends StatefulWidget {
  const _ImagePages({
    super.key,
    required this.files,
    required this.onPage,
    required this.version,
  });

  final int version;
  final List<File> files;
  final ValueChanged<int> onPage;

  @override
  State<_ImagePages> createState() => _ImagePagesState();
}

class _ImagePagesState extends State<_ImagePages> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        PageView.builder(
          itemCount: widget.files.length,
          onPageChanged: (i) {
            widget.onPage(i);
            setState(() => _i = i);
          },
          itemBuilder: (context, i) => InteractiveViewer(
            minScale: 1,
            maxScale: 6,
            child: Center(
              child: Image.file(
                widget.files[i],
                key: ValueKey('${widget.version}-$i'),
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) =>
                    const Center(child: Text('Gambar tidak bisa dibuka')),
              ),
            ),
          ),
        ),
        if (widget.files.length > 1)
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_i + 1} / ${widget.files.length}',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _PdfBody extends StatefulWidget {
  const _PdfBody({super.key, required this.file});

  final File file;

  @override
  State<_PdfBody> createState() => _PdfBodyState();
}

class _PdfBodyState extends State<_PdfBody> {
  late final PdfControllerPinch _controller =
      PdfControllerPinch(document: PdfDocument.openFile(widget.file.path));
  int _page = 1;
  int _total = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        PdfViewPinch(
          controller: _controller,
          onDocumentLoaded: (doc) => setState(() => _total = doc.pagesCount),
          onPageChanged: (page) => setState(() => _page = page),
        ),
        if (_total > 1)
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '$_page / $_total',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class EditDocScreen extends StatefulWidget {
  const EditDocScreen({super.key, required this.store, required this.doc});

  final Store store;
  final Doc doc;

  @override
  State<EditDocScreen> createState() => _EditDocScreenState();
}

class _EditDocScreenState extends State<EditDocScreen> {
  late final MetaDraft _draft = MetaDraft.from(widget.doc);

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await widget.store.updateDoc(
      widget.doc,
      title: _draft.title.text.trim(),
      category: _draft.category ?? widget.doc.category,
      tags: _draft.tagList,
      note: _draft.note.text.trim(),
      expiry: _draft.expiry,
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _draft.title.text.trim().isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Ubah berkas')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  MetaFields(draft: _draft, store: widget.store, onChanged: () => setState(() {})),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: canSave ? _save : null,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: Text('Simpan perubahan'),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
