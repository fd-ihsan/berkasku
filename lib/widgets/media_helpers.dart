import 'dart:io';
import 'dart:math';

import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';

/// Buka scanner dokumen Google (deteksi tepi otomatis, potong, putar, filter).
/// Melempar error jika dibatalkan atau Google Play Services tidak tersedia.
Future<List<String>> scanDocuments({int pageLimit = 10}) async {
  final scanner = DocumentScanner(
    options: DocumentScannerOptions(
      documentFormats: {DocumentFormat.jpeg},
      mode: ScannerMode.full,
      pageLimit: pageLimit,
      isGalleryImport: true,
    ),
  );
  try {
    final result = await scanner.scanDocument();
    final images = result.images ?? <String>[];
    return [
      for (final s in images) s.startsWith('file:') ? Uri.parse(s).toFilePath() : s,
    ];
  } finally {
    try {
      await scanner.close();
    } catch (_) {}
  }
}

/// Buka editor potong + putar manual. Mengembalikan path hasil, atau null jika batal.
Future<String?> cropImagePath(String path) async {
  try {
    final dynamic r = await ImageCropper().cropImage(
      sourcePath: path,
      uiSettings: [
        AndroidUiSettings(
          toolbarTitle: 'Potong dan putar',
          lockAspectRatio: false,
          initAspectRatio: CropAspectRatioPreset.original,
        ),
      ],
    );
    if (r == null) return null;
    return r.path as String?;
  } catch (_) {
    return null;
  }
}


/// Putar seluruh gambar 90 derajat searah jarum jam, tanpa memotong.
/// Mengembalikan path file baru (sementara), atau null jika gagal.
Future<String?> rotateImage90(String path) async {
  try {
    final dir = await getTemporaryDirectory();
    final out = p.join(dir.path, 'putar_${DateTime.now().microsecondsSinceEpoch}.jpg');
    final r = await FlutterImageCompress.compressAndGetFile(
      path,
      out,
      quality: 92,
      minWidth: 6000,
      minHeight: 6000,
      rotate: 90,
      format: CompressFormat.jpeg,
    );
    return r?.path;
  } catch (_) {
    return null;
  }
}


/// Ubah setiap halaman PDF jadi file JPG (sementara). Melempar jika PDF tidak bisa dibaca.
Future<List<String>> pdfToJpgs(
  String path, {
  void Function(int done, int total)? onProgress,
}) async {
  final out = <String>[];
  final tmp = await getTemporaryDirectory();
  final stamp = DateTime.now().microsecondsSinceEpoch;
  final doc = await PdfDocument.openFile(path);
  try {
    final total = doc.pagesCount;
    for (var i = 1; i <= total; i++) {
      onProgress?.call(i, total);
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
  return out;
}
