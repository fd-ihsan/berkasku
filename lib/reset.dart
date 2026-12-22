import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Hapus semua data aplikasi di HP ini (berkas lokal, PIN, kunci, login), lalu
/// tutup aplikasi. Data yang sudah tersinkron tetap ada di Google Drive.
/// Saat dibuka lagi, aplikasi mulai dari awal dan memulihkan dari Drive.
Future<void> wipeLocalDataAndExit() async {
  try {
    await GoogleSignIn().signOut();
  } catch (_) {}
  try {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'berkasku'));
    if (await dir.exists()) await dir.delete(recursive: true);
  } catch (_) {}
  try {
    await const FlutterSecureStorage(
      aOptions: AndroidOptions(encryptedSharedPreferences: true),
    ).deleteAll();
  } catch (_) {}
  // Matikan proses agar tidak ada penyimpanan tertunda yang menulis ulang data lama.
  exit(0);
}
