import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../security.dart';
import '../storage.dart';
import '../widgets/common.dart';
import '../widgets/meta_fields.dart';

class AddDocScreen extends StatefulWidget {
  const AddDocScreen({super.key, required this.store, required this.sec});

  final Store store;
  final Security sec;

  @override
  State<AddDocScreen> createState() => _AddDocScreenState();
}

class _AddDocScreenState extends State<AddDocScreen> {
  final MetaDraft _draft = MetaDraft();
  final ImagePicker _picker = ImagePicker();
  final List<String> _paths = [];
  String? _type; // 'image' | 'pdf'
  bool _saving = false;

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  bool get _canSave => _paths.isNotEmpty && _draft.title.text.trim().isNotEmpty && !_saving;

  void _addImages(List<String> list) {
    if (!mounted) return;
    setState(() {
      if (_type != 'image') _paths.clear();
      _type = 'image';
      _paths.addAll(list);
    });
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
    setState(() {
      _type = 'pdf';
      _paths
        ..clear()
        ..add(path);
      if (_draft.title.text.trim().isEmpty) {
        _draft.title.text = p.basenameWithoutExtension(path);
      }
    });
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await widget.store.createDoc(
        title: _draft.title.text.trim(),
        category: _draft.category,
        tags: _draft.tagList,
        note: _draft.note.text.trim(),
        expiry: _draft.expiry,
        type: _type!,
        sources: List<String>.of(_paths),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      snack(context, 'Gagal menyimpan: $e');
    }
  }

  Widget _sourceButton(IconData icon, String label, VoidCallback onTap) {
    return Expanded(
      child: OutlinedButton(
        onPressed: _saving ? null : onTap,
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [Icon(icon), const SizedBox(height: 4), Text(label)],
        ),
      ),
    );
  }

  Widget _preview() {
    if (_paths.isEmpty) {
      return Container(
        height: 90,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text('Pilih sumber berkas di atas'),
      );
    }
    if (_type == 'pdf') {
      return ListTile(
        shape: RoundedRectangleBorder(
          side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
          borderRadius: BorderRadius.circular(12),
        ),
        leading: const Icon(Icons.picture_as_pdf_outlined),
        title: Text(p.basename(_paths.first), maxLines: 1, overflow: TextOverflow.ellipsis),
        trailing: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => setState(() {
            _paths.clear();
            _type = null;
          }),
        ),
      );
    }
    return SizedBox(
      height: 110,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _paths.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) => Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.file(
                File(_paths[i]),
                width: 110,
                height: 110,
                fit: BoxFit.cover,
                cacheWidth: 330,
              ),
            ),
            Positioned(
              top: 2,
              right: 2,
              child: InkWell(
                onTap: () => setState(() {
                  _paths.removeAt(i);
                  if (_paths.isEmpty) _type = null;
                }),
                child: const CircleAvatar(
                  radius: 12,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.close, size: 16, color: Colors.white),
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
                      _sourceButton(Icons.photo_camera_outlined, 'Kamera', _camera),
                      const SizedBox(width: 8),
                      _sourceButton(Icons.photo_library_outlined, 'Galeri', _gallery),
                      const SizedBox(width: 8),
                      _sourceButton(Icons.picture_as_pdf_outlined, 'PDF', _pdf),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _type == 'image'
                        ? '${_paths.length} halaman. Tekan Kamera/Galeri lagi untuk menambah halaman.'
                        : 'Foto otomatis diperkecil agar hemat penyimpanan.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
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
