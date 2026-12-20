import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image_cropper/image_cropper.dart';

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
