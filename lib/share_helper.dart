import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import 'models.dart';
import 'security.dart';
import 'storage.dart';
import 'widgets/common.dart';

enum ShareKind { jpgPage, jpgAll, pdf }

String _safeName(String s) {
  final t = s.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '').trim().replaceAll(' ', '_');
  return t.isEmpty ? 'berkas' : t;
}

/// Bagikan berkas lewat menu share Android. File sementara dihapus setelahnya.
Future<void> shareDoc(
  BuildContext context, {
  required Store store,
  required Security sec,
  required Doc doc,
  required ShareKind kind,
  int page = 0,
}) async {
  final ok = await confirmDialog(
    context,
    title: 'Bagikan berkas?',
    message: 'Berkas pribadi akan dikirim ke aplikasi yang Anda pilih. '
        'Pastikan penerimanya tepercaya.',
    yes: 'Lanjut',
  );
  if (!ok || !context.mounted) return;

  final tmp = await getTemporaryDirectory();
  final dir = await Directory(p.join(tmp.path, 'share_${DateTime.now().millisecondsSinceEpoch}'))
      .create(recursive: true);
  try {
    final name = _safeName(doc.title);
    final files = <XFile>[];
    if (doc.isPdf) {
      final out = File(p.join(dir.path, '$name.pdf'));
      await store.fileOf(doc.pages.first).copy(out.path);
      files.add(XFile(out.path, mimeType: 'application/pdf'));
    } else if (kind == ShareKind.pdf) {
      final pdf = pw.Document();
      for (final rel in doc.pages) {
        final bytes = await store.fileOf(rel).readAsBytes();
        final img = pw.MemoryImage(bytes);
        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: const pw.EdgeInsets.all(16),
            build: (_) => pw.Center(child: pw.Image(img, fit: pw.BoxFit.contain)),
          ),
        );
      }
      final out = File(p.join(dir.path, '$name.pdf'));
      await out.writeAsBytes(await pdf.save());
      files.add(XFile(out.path, mimeType: 'application/pdf'));
    } else {
      final idx = kind == ShareKind.jpgPage ? [page.clamp(0, doc.pages.length - 1).toInt()] : List<int>.generate(doc.pages.length, (i) => i);
      for (final i in idx) {
        final suffix = doc.pages.length > 1 ? '_${i + 1}' : '';
        final out = File(p.join(dir.path, '$name$suffix.jpg'));
        await store.fileOf(doc.pages[i]).copy(out.path);
        files.add(XFile(out.path, mimeType: 'image/jpeg'));
      }
    }
    await sec.external(() => Share.shareXFiles(files, subject: doc.title));
  } catch (_) {
    if (context.mounted) snack(context, 'Gagal menyiapkan berkas');
  } finally {
    // Beri waktu aplikasi tujuan membaca file sebelum dibersihkan.
    Future<void>.delayed(const Duration(minutes: 2), () async {
      try {
        await dir.delete(recursive: true);
      } catch (_) {}
    });
  }
}

/// Lembar pilihan format bagikan. Mengembalikan null jika dibatalkan.
Future<ShareKind?> pickShareKind(BuildContext context, Doc doc) {
  if (doc.isPdf) return Future.value(ShareKind.pdf);
  return showModalBottomSheet<ShareKind>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            leading: const Icon(Icons.image_outlined),
            title: const Text('Halaman ini sebagai JPG'),
            onTap: () => Navigator.pop(ctx, ShareKind.jpgPage),
          ),
          if (doc.pages.length > 1)
            ListTile(
              leading: const Icon(Icons.collections_outlined),
              title: Text('Semua ${doc.pages.length} halaman sebagai JPG'),
              onTap: () => Navigator.pop(ctx, ShareKind.jpgAll),
            ),
          ListTile(
            leading: const Icon(Icons.picture_as_pdf_outlined),
            title: Text(doc.pages.length > 1 ? 'Gabung jadi satu PDF' : 'Sebagai PDF'),
            onTap: () => Navigator.pop(ctx, ShareKind.pdf),
          ),
        ],
      ),
    ),
  );
}
