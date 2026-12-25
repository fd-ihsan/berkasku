import 'dart:io';

import 'package:flutter/material.dart';

import '../security.dart';
import '../storage.dart';
import '../widgets/common.dart';
import '../widgets/page_sources.dart';
import 'add_doc_screen.dart' show kMaxPagesPerDoc;
import 'edit_image_screen.dart';

/// Tambah halaman ke berkas yang sudah ada.
class AddPagesScreen extends StatefulWidget {
  const AddPagesScreen({
    super.key,
    required this.store,
    required this.sec,
    required this.docId,
    required this.source,
  });

  final Store store;
  final Security sec;
  final String docId;
  final PageSource source;

  @override
  State<AddPagesScreen> createState() => _AddPagesScreenState();
}

class _AddPagesScreenState extends State<AddPagesScreen> {
  final List<String> _paths = [];
  String? _busy = 'Membuka...';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _pick(first: true));
  }

  Future<void> _pick({bool first = false}) async {
    setState(() => _busy = 'Membuka...');
    List<String> list = const [];
    try {
      list = await pickPages(
        widget.sec,
        widget.source,
        onStatus: (t) {
          if (mounted) setState(() => _busy = t);
        },
      );
    } catch (_) {
      if (mounted) {
        snack(context, widget.source == PageSource.pdf
            ? 'PDF tidak bisa dibaca (mungkin rusak atau terkunci kata sandi).'
            : 'Dibatalkan atau tidak tersedia. Coba "Foto biasa".');
      }
    }
    if (!mounted) return;
    if (list.isEmpty && first && _paths.isEmpty) {
      Navigator.pop(context, false);
      return;
    }
    setState(() {
      _busy = null;
      _paths.addAll(list);
    });
  }

  Future<void> _edit(int i) async {
    final out = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => EditImageScreen(path: _paths[i], sec: widget.sec)),
    );
    if (out == null || !mounted) return;
    setState(() => _paths[i] = out);
  }

  Future<void> _save() async {
    final doc = widget.store.docById(widget.docId);
    if (doc == null) return;
    if (doc.pages.length + _paths.length > kMaxPagesPerDoc) {
      snack(context, 'Maksimal $kMaxPagesPerDoc halaman per berkas. Kurangi beberapa foto.');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.store.addPages(doc, _paths);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      snack(context, 'Gagal menambah halaman: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.store.docById(widget.docId);
    final start = (doc?.pages.length ?? 0) + 1;
    final over = doc != null && doc.pages.length + _paths.length > kMaxPagesPerDoc;
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah halaman')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    _paths.isEmpty
                        ? 'Memilih gambar...'
                        : '${_paths.length} halaman baru, menjadi halaman $start dan seterusnya. '
                            'Tekan foto untuk pratinjau, memutar, atau memotong.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (over)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Melebihi $kMaxPagesPerDoc halaman per berkas. Hapus beberapa foto.',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (_busy != null) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(),
                    const SizedBox(height: 4),
                    Text(_busy!, style: Theme.of(context).textTheme.bodySmall),
                  ],
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (var i = 0; i < _paths.length; i++)
                        SizedBox(
                          width: 104,
                          height: 104,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: GestureDetector(
                                  onTap: _saving ? null : () => _edit(i),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.file(
                                      File(_paths[i]),
                                      key: ValueKey(_paths[i]),
                                      fit: BoxFit.cover,
                                      cacheWidth: 320,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 3,
                                right: 3,
                                child: InkWell(
                                  onTap: _saving ? null : () => setState(() => _paths.removeAt(i)),
                                  child: const CircleAvatar(
                                    radius: 12,
                                    backgroundColor: Colors.black54,
                                    child: Icon(Icons.close, size: 15, color: Colors.white),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 4,
                                left: 8,
                                child: Text(
                                  '${start + i}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                    shadows: [Shadow(blurRadius: 4, color: Colors.black87)],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  if (widget.source != PageSource.pdf && _paths.isNotEmpty && _busy == null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _saving ? null : _pick,
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah foto lagi'),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: (_paths.isEmpty || _busy != null || _saving || over) ? null : _save,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text('Tambahkan ${_paths.length} halaman'),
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
