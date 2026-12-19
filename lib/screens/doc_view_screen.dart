import 'dart:io';

import 'package:flutter/material.dart';
import 'package:pdfx/pdfx.dart';

import '../models.dart';
import '../storage.dart';
import '../widgets/common.dart';
import '../widgets/meta_fields.dart';

class DocViewScreen extends StatelessWidget {
  const DocViewScreen({super.key, required this.store, required this.docId});

  final Store store;
  final String docId;

  Future<void> _delete(BuildContext context, Doc doc) async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus berkas?',
      message: '"${doc.title}" akan dihapus dari HP ini.',
      yes: 'Hapus',
      danger: true,
    );
    if (!ok) return;
    await store.deleteDoc(doc);
    if (context.mounted) Navigator.pop(context);
  }

  void _info(BuildContext context, Doc doc) {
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
        final doc = store.docById(docId);
        if (doc == null) return const Scaffold(body: SizedBox.shrink());
        return Scaffold(
          appBar: AppBar(
            title: Text(doc.title, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: 'Detail',
                icon: const Icon(Icons.info_outline),
                onPressed: () => _info(context, doc),
              ),
              IconButton(
                tooltip: 'Ubah',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => EditDocScreen(store: store, doc: doc)),
                ),
              ),
              IconButton(
                tooltip: 'Hapus',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context, doc),
              ),
            ],
          ),
          body: doc.isPdf
              ? _PdfBody(key: ValueKey(doc.id), file: store.fileOf(doc.pages.first))
              : _ImagePages(
                  key: ValueKey(doc.id),
                  files: [for (final r in doc.pages) store.fileOf(r)],
                ),
        );
      },
    );
  }
}

class _ImagePages extends StatefulWidget {
  const _ImagePages({super.key, required this.files});

  final List<File> files;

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
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (context, i) => InteractiveViewer(
            minScale: 1,
            maxScale: 6,
            child: Center(
              child: Image.file(
                widget.files[i],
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
      category: _draft.category,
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
                  MetaFields(draft: _draft, onChanged: () => setState(() {})),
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
