import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import '../security.dart';
import 'media_helpers.dart';

enum PageSource { scan, gallery, camera, pdf }

/// Ambil gambar dari sumber yang dipilih. PDF diubah jadi satu gambar per halaman.
/// Hasil kosong jika dibatalkan. Melempar jika gagal.
Future<List<String>> pickPages(
  Security sec,
  PageSource source, {
  void Function(String text)? onStatus,
}) async {
  final picker = ImagePicker();
  switch (source) {
    case PageSource.scan:
      return sec.external(() => scanDocuments());
    case PageSource.gallery:
      final xs = await sec.external(() => picker.pickMultiImage());
      return xs.map((e) => e.path).toList();
    case PageSource.camera:
      final x = await sec.external(() => picker.pickImage(source: ImageSource.camera));
      return x == null ? <String>[] : [x.path];
    case PageSource.pdf:
      final r = await sec.external(
        () => FilePicker.platform.pickFiles(
          type: FileType.custom,
          allowedExtensions: ['pdf'],
        ),
      );
      final path = (r == null || r.files.isEmpty) ? null : r.files.first.path;
      if (path == null) return <String>[];
      onStatus?.call('Membaca PDF...');
      return pdfToJpgs(
        path,
        onProgress: (i, t) => onStatus?.call('Mengubah PDF jadi gambar... $i/$t'),
      );
  }
}
