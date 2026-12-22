import 'dart:io';

import 'package:flutter/material.dart';

import '../security.dart';
import '../widgets/common.dart';
import '../widgets/media_helpers.dart';

/// Pratinjau besar sebelum diunggah, dengan tombol Putar 90° dan Potong.
/// Mengembalikan path gambar hasil (jika diubah), atau null jika tidak ada perubahan.
class EditImageScreen extends StatefulWidget {
  const EditImageScreen({super.key, required this.path, required this.sec});

  final String path;
  final Security sec;

  @override
  State<EditImageScreen> createState() => _EditImageScreenState();
}

class _EditImageScreenState extends State<EditImageScreen> {
  late String _path = widget.path;
  bool _busy = false;

  bool get _changed => _path != widget.path;

  Future<void> _rotate() async {
    setState(() => _busy = true);
    final out = await rotateImage90(_path);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (out != null) _path = out;
    });
    if (out == null) snack(context, 'Gagal memutar gambar');
  }

  Future<void> _crop() async {
    final out = await widget.sec.external(() => cropImagePath(_path));
    if (out == null || !mounted) return;
    setState(() => _path = out);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pratinjau'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _changed ? _path : null),
            child: const Text('Selesai'),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  InteractiveViewer(
                    minScale: 1,
                    maxScale: 6,
                    child: Center(
                      child: Image.file(
                        File(_path),
                        key: ValueKey(_path),
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        errorBuilder: (_, __, ___) =>
                            const Center(child: Text('Gambar tidak bisa dibuka')),
                      ),
                    ),
                  ),
                  if (_busy) const Center(child: CircularProgressIndicator()),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _rotate,
                      icon: const Icon(Icons.rotate_right),
                      label: const Text('Putar 90°'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _crop,
                      icon: const Icon(Icons.crop),
                      label: const Text('Potong'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
