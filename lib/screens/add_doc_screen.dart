import 'dart:io';
import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

import '../security.dart';
import '../storage.dart';
import '../widgets/common.dart';
import '../widgets/media_helpers.dart';
import '../widgets/meta_fields.dart';
import 'edit_image_screen.dart';

/// Batas halaman per berkas. Lebih dari ini dipecah jadi beberapa berkas.
const int kMaxPagesPerDoc = 30;

class AddDocScreen extends StatefulWidget {
  const AddDocScreen({
    super.key,
    required this.store,
    required this.sec,
    this.initialCategory,
  });

  final Store store;
  final Security sec;

  /// Kategori awal (terisi otomatis jika dibuka dari dalam sebuah kategori).
  final String? initialCategory;

  @override
  State<AddDocScreen> createState() => _AddDocScreenState();
}

class _AddDocScreenState extends State<AddDocScreen> {
  late final MetaDraft _draft = MetaDraft(category: widget.initialCategory);
  final ImagePicker _picker = ImagePicker();
  final List<String> _paths = [];
  String? _type; // selalu 'image' (PDF diubah jadi gambar)
  bool _saving = false;
  String? _busyText; // sedang mengubah PDF jadi gambar

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  bool get _canSave => _paths.isNotEmpty && _draft.title.text.trim().isNotEmpty && !_saving && _busyText == null;

  void _addImages(List<String> list) {
    if (!mounted) return;
    setState(() {
      if (_type != 'image') _paths.clear();
      _type = 'image';
      _paths.addAll(list);
    });
  }

  Future<void> _scan() async {
    try {
      final list = await widget.sec.external(() => scanDocuments());
      if (list.isEmpty) return;
      _addImages(list);
    } catch (_) {
      if (mounted) {
        snack(context, 'Scan dibatalkan atau tidak tersedia. Coba "Foto biasa".');
      }
    }
  }

  Future<void> _camera() async {
    final x = await widget.sec.external(() => _picker.pickImage(source: ImageSource.camera));
    if (x == null) return;
    _addImages([x.path]);
  }

  Future<void> _gallery() async {
    final xs = await widget.sec.external(() => _picker.pickMultiImage());
    if (xs.isEmpty) return;
    _addImages(xs.map((e) => e.path).toList());
  }

  Future<void> _pdf() async {
    final r = await widget.sec.external(
      () => FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      ),
    );
    final path = (r == null || r.files.isEmpty) ? null : r.files.first.path;
    if (path == null || !mounted) return;
    setState(() => _busyText = 'Membaca PDF...');
    final out = <String>[];
    try {
      final tmp = await getTemporaryDirectory();
      final stamp = DateTime.now().microsecondsSinceEpoch;
      final doc = await PdfDocument.openFile(path);
      try {
        final total = doc.pagesCount;
        for (var i = 1; i <= total; i++) {
          if (!mounted) return;
          setState(() => _busyText = 'Mengubah PDF jadi gambar... $i/$total');
          final page = await doc.getPage(i);
          try {
            final scale = (1500 / min(page.width, page.height)).clamp(1.0, 3.0).toDouble();
            final img = await page.render(
              width: page.width * scale,
              height: page.height * scale,
              format: PdfPageImageFormat.jpeg,
              backgroundColor: '#FFFFFF',
              quality: 85,
            );
            if (img == null) continue;
            final f = File(p.join(tmp.path, 'pdf_${stamp}_$i.jpg'));
            await f.writeAsBytes(img.bytes);
            out.add(f.path);
          } finally {
            await page.close();
          }
        }
      } finally {
        await doc.close();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _busyText = null);
        snack(context, 'PDF tidak bisa dibaca (mungkin rusak atau terkunci kata sandi).');
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _busyText = null;
      if (out.isEmpty) return;
      if (_type != 'image') _paths.clear();
      _type = 'image';
      _paths.addAll(out);
      if (_draft.title.text.trim().isEmpty) {
        _draft.title.text = p.basenameWithoutExtension(path);
      }
    });
    if (out.isEmpty) snack(context, 'PDF kosong, tidak ada halaman.');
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
    if (_draft.category == null) {
      setState(() => _draft.categoryError = true);
      snack(context, 'Pilih kategori dulu');
      return;
    }
    setState(() => _saving = true);
    try {
      final title = _draft.title.text.trim();
      final parts = (_paths.length / kMaxPagesPerDoc).ceil();
      for (var k = 0; k < parts; k++) {
        final chunk = _paths.sublist(
          k * kMaxPagesPerDoc,
          min((k + 1) * kMaxPagesPerDoc, _paths.length),
        );
        await widget.store.createDoc(
          title: parts > 1 ? '$title (${k + 1})' : title,
          category: _draft.category!,
          tags: _draft.tagList,
          note: _draft.note.text.trim(),
          expiry: _draft.expiry,
          type: 'image',
          sources: chunk,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      snack(context, 'Gagal menyimpan: $e');
    }
  }

  Widget _sourceButton(IconData icon, String label, VoidCallback onTap, {bool primary = false}) {
    final child = Column(
      mainAxisSize: MainAxisSize.min,
      children: [Icon(icon), const SizedBox(height: 4), Text(label)],
    );
    const pad = EdgeInsets.symmetric(vertical: 14);
    return Expanded(
      child: primary
          ? FilledButton(
              onPressed: (_saving || _busyText != null) ? null : onTap,
              style: FilledButton.styleFrom(padding: pad),
              child: child,
            )
          : OutlinedButton(
              onPressed: (_saving || _busyText != null) ? null : onTap,
              style: OutlinedButton.styleFrom(padding: pad),
              child: child,
            ),
    );
  }

  Widget _preview() {
    final scheme = Theme.of(context).colorScheme;
    if (_paths.isEmpty) {
      return Container(
        height: 90,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: scheme.outlineVariant),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Text('Pilih sumber berkas di atas'),
      );
    }
    return SizedBox(
      height: 130,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _paths.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) => Stack(
          children: [
            GestureDetector(
              onTap: _saving ? null : () => _edit(i),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.file(
                  File(_paths[i]),
                  key: ValueKey(_paths[i]),
                  width: 130,
                  height: 130,
                  fit: BoxFit.cover,
                  cacheWidth: 390,
                ),
              ),
            ),
            Positioned(
              top: 4,
              right: 4,
              child: InkWell(
                onTap: () => setState(() {
                  _paths.removeAt(i);
                  if (_paths.isEmpty) _type = null;
                }),
                child: const CircleAvatar(
                  radius: 13,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.close, size: 16, color: Colors.white),
                ),
              ),
            ),
            Positioned(
              bottom: 4,
              right: 4,
              child: InkWell(
                onTap: _saving ? null : () => _edit(i),
                child: const CircleAvatar(
                  radius: 15,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.crop_rotate, size: 18, color: Colors.white),
                ),
              ),
            ),
            Positioned(
              bottom: 6,
              left: 8,
              child: Text(
                '${i + 1}',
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah berkas')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      _sourceButton(Icons.document_scanner_outlined, 'Scan', _scan, primary: true),
                      const SizedBox(width: 8),
                      _sourceButton(Icons.photo_library_outlined, 'Galeri', _gallery),
                      const SizedBox(width: 8),
                      _sourceButton(Icons.picture_as_pdf_outlined, 'PDF', _pdf),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: (_saving || _busyText != null) ? null : _camera,
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: const Text('Foto biasa (tanpa scan)'),
                    ),
                  ),
                  Text(
                    _type == 'image'
                        ? '${_paths.length} halaman. Tekan foto untuk pratinjau, memutar, atau memotong.'
                        : 'Scan memotong tepi dokumen otomatis. PDF diubah jadi gambar per halaman.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (_paths.length > kMaxPagesPerDoc)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        'Lebih dari $kMaxPagesPerDoc halaman: disimpan jadi '
                        '${(_paths.length / kMaxPagesPerDoc).ceil()} berkas '
                        '(maks $kMaxPagesPerDoc halaman per berkas).',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Theme.of(context).colorScheme.tertiary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (_busyText != null) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(),
                    const SizedBox(height: 4),
                    Text(_busyText!, style: Theme.of(context).textTheme.bodySmall),
                  ],
                  const SizedBox(height: 12),
                  _preview(),
                  const SizedBox(height: 20),
                  MetaFields(draft: _draft, onChanged: () => setState(() {})),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _canSave ? _save : null,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: _saving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Simpan'),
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
