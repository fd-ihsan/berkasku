import 'dart:convert';
import 'dart:typed_data';

/// Pembuat PDF sederhana: satu gambar JPEG per halaman A4, tanpa paket tambahan.
/// JPEG dimasukkan apa adanya (DCTDecode), jadi ukuran file tetap kecil.
class JpegInfo {
  JpegInfo(this.width, this.height, this.components);
  final int width;
  final int height;
  final int components;
}

JpegInfo? readJpegInfo(Uint8List b) {
  if (b.length < 4 || b[0] != 0xFF || b[1] != 0xD8) return null;
  var i = 2;
  while (i + 9 < b.length) {
    if (b[i] != 0xFF) {
      i++;
      continue;
    }
    final m = b[i + 1];
    if (m == 0xFF) {
      i++;
      continue;
    }
    if (m == 0xD8 || m == 0x01 || (m >= 0xD0 && m <= 0xD7)) {
      i += 2;
      continue;
    }
    final len = (b[i + 2] << 8) | b[i + 3];
    final isSof = m >= 0xC0 && m <= 0xCF && m != 0xC4 && m != 0xC8 && m != 0xCC;
    if (isSof) {
      final h = (b[i + 5] << 8) | b[i + 6];
      final w = (b[i + 7] << 8) | b[i + 8];
      return JpegInfo(w, h, b[i + 9]);
    }
    i += 2 + len;
  }
  return null;
}

Uint8List buildPdfFromJpegs(List<Uint8List> jpegs) {
  const pw = 595.0, ph = 842.0, margin = 16.0;
  final out = BytesBuilder();
  final offsets = <int>[];
  var n = 0;

  void raw(List<int> d) => out.add(d);
  void text(String s) => raw(latin1.encode(s));

  int begin() {
    offsets.add(out.length);
    n++;
    text('$n 0 obj\n');
    return n;
  }

  text('%PDF-1.4\n');
  // Objek 1: katalog, 2: daftar halaman. Halaman i memakai objek 3+3i.. (halaman, isi, gambar).
  final count = jpegs.length;
  final pageIds = [for (var i = 0; i < count; i++) 3 + i * 3];

  begin();
  text('<< /Type /Catalog /Pages 2 0 R >>\nendobj\n');
  begin();
  text('<< /Type /Pages /Count $count /Kids [${pageIds.map((e) => '$e 0 R').join(' ')}] >>\nendobj\n');

  for (var i = 0; i < count; i++) {
    final data = jpegs[i];
    final info = readJpegInfo(data);
    if (info == null) throw const FormatException('Bukan JPEG');
    final scale = ((pw - 2 * margin) / info.width) < ((ph - 2 * margin) / info.height)
        ? (pw - 2 * margin) / info.width
        : (ph - 2 * margin) / info.height;
    final w = info.width * scale;
    final h = info.height * scale;
    final x = (pw - w) / 2;
    final y = (ph - h) / 2;
    final pageId = 3 + i * 3;
    final contentId = pageId + 1;
    final imageId = pageId + 2;
    final content = 'q ${w.toStringAsFixed(2)} 0 0 ${h.toStringAsFixed(2)} '
        '${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} cm /Im0 Do Q';
    final cs = info.components == 1
        ? '/DeviceGray'
        : info.components == 4
            ? '/DeviceCMYK'
            : '/DeviceRGB';

    begin();
    text('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] '
        '/Resources << /XObject << /Im0 $imageId 0 R >> >> /Contents $contentId 0 R >>\nendobj\n');
    begin();
    text('<< /Length ${content.length} >>\nstream\n$content\nendstream\nendobj\n');
    begin();
    text('<< /Type /XObject /Subtype /Image /Width ${info.width} /Height ${info.height} '
        '/ColorSpace $cs /BitsPerComponent 8 /Filter /DCTDecode '
        '${info.components == 4 ? '/Decode [1 0 1 0 1 0 1 0] ' : ''}/Length ${data.length} >>\nstream\n');
    raw(data);
    text('\nendstream\nendobj\n');
  }

  final xref = out.length;
  text('xref\n0 ${n + 1}\n0000000000 65535 f \n');
  for (final o in offsets) {
    text('${o.toString().padLeft(10, '0')} 00000 n \n');
  }
  text('trailer\n<< /Size ${n + 1} /Root 1 0 R >>\nstartxref\n$xref\n%%EOF\n');
  return out.toBytes();
}
