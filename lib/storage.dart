import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'ocr.dart';
import 'widgets/media_helpers.dart';

/// Sisi terpendek foto setelah dikompres (px). 1200 => foto 4:3 jadi ~1600x1200.
const int kImageMinSide = 1200;
const int kImageQuality = 80;

String newId() {
  final r = Random.secure();
  return DateTime.now().microsecondsSinceEpoch.toRadixString(36) +
      r.nextInt(1 << 31).toRadixString(36);
}

class Store extends ChangeNotifier {
  late Directory root;
  List<Profile> profiles = [];
  List<Doc> docs = [];
  String currentProfileId = '';

  /// ID file Drive dari berkas yang sudah dihapus di HP, menunggu dibuang dari Drive.
  List<String> pendingDriveTrash = [];

  File get _dbFile => File(p.join(root.path, 'db.json'));

  Profile get currentProfile =>
      profiles.firstWhere((e) => e.id == currentProfileId, orElse: () => profiles.first);

  Future<void> load() async {
    final base = await getApplicationDocumentsDirectory();
    root = Directory(p.join(base.path, 'berkasku'));
    await root.create(recursive: true);

    if (await _dbFile.exists()) {
      try {
        final j = jsonDecode(await _dbFile.readAsString()) as Map<String, dynamic>;
        profiles = ((j['profiles'] as List?) ?? const [])
            .map((e) => Profile.fromJson(e as Map<String, dynamic>))
            .toList();
        docs = ((j['docs'] as List?) ?? const [])
            .map((e) => Doc.fromJson(e as Map<String, dynamic>))
            .toList();
        currentProfileId = (j['current'] as String?) ?? '';
        pendingDriveTrash =
            ((j['trash'] as List?) ?? const []).map((e) => e.toString()).toList();
      } catch (_) {
        // db rusak: mulai dari kosong, file tetap ada di folder.
      }
    }
    if (profiles.isEmpty) {
      profiles = [Profile(id: newId(), name: 'Saya')];
    }
    if (!profiles.any((e) => e.id == currentProfileId)) {
      currentProfileId = profiles.first.id;
    }
    await _save();
  }

  Future<void> _save() async {
    final tmp = File('${_dbFile.path}.tmp');
    await tmp.writeAsString(jsonEncode({
      'profiles': profiles.map((e) => e.toJson()).toList(),
      'docs': docs.map((e) => e.toJson()).toList(),
      'current': currentProfileId,
      'trash': pendingDriveTrash,
    }));
    await tmp.rename(_dbFile.path);
  }

  File fileOf(String rel) => File(p.join(root.path, rel));

  // ---------- Profil ----------

  Future<void> switchProfile(String id) async {
    if (id == currentProfileId) return;
    currentProfileId = id;
    await _save();
    notifyListeners();
  }

  Future<void> addProfile(String name) async {
    final pr = Profile(id: newId(), name: name);
    profiles.add(pr);
    currentProfileId = pr.id;
    await _save();
    notifyListeners();
  }

  Future<void> renameProfile(String id, String name) async {
    final i = profiles.indexWhere((e) => e.id == id);
    if (i < 0) return;
    profiles[i].name = name;
    await _save();
    notifyListeners();
  }

  /// Mengembalikan false jika ini profil terakhir (tidak boleh dihapus).
  Future<bool> deleteProfile(String id) async {
    if (profiles.length <= 1) return false;
    for (final d in docs.where((d) => d.profileId == id)) {
      pendingDriveTrash.addAll(d.driveIds.values);
    }
    profiles.removeWhere((e) => e.id == id);
    docs.removeWhere((d) => d.profileId == id);
    final dir = Directory(p.join(root.path, id));
    if (await dir.exists()) await dir.delete(recursive: true);
    if (currentProfileId == id) currentProfileId = profiles.first.id;
    await _save();
    notifyListeners();
    return true;
  }

  int docCount(String profileId) => docs.where((d) => d.profileId == profileId).length;

  // ---------- Berkas ----------

  Doc? docById(String id) {
    for (final d in docs) {
      if (d.id == id) return d;
    }
    return null;
  }

  List<Doc> search(String query, String? category) {
    final words = query.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final list = docs.where((d) {
      if (d.profileId != currentProfileId) return false;
      if (category != null && d.category != category) return false;
      if (words.isEmpty) return true;
      final hay = '${d.title} ${d.category} ${d.tags.join(' ')} ${d.note} ${d.ocr ?? ''}'.toLowerCase();
      return words.every((w) => hay.contains(w));
    }).toList();
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  Future<void> _saveImage(String src, String dst) async {
    try {
      final r = await FlutterImageCompress.compressAndGetFile(
        src,
        dst,
        minWidth: kImageMinSide,
        minHeight: kImageMinSide,
        quality: kImageQuality,
        format: CompressFormat.jpeg,
      );
      if (r == null) await File(src).copy(dst);
    } catch (_) {
      await File(src).copy(dst);
    }
  }

  Future<Doc> createDoc({
    required String title,
    required String category,
    required List<String> tags,
    required String note,
    required DateTime? expiry,
    required String type,
    required List<String> sources,
  }) async {
    final id = newId();
    final rel = p.join(currentProfileId, id);
    final dir = Directory(p.join(root.path, rel));
    await dir.create(recursive: true);
    final pages = <String>[];
    try {
      for (var i = 0; i < sources.length; i++) {
        final name = type == 'pdf' ? 'berkas.pdf' : 'hal${i + 1}.jpg';
        final dst = p.join(dir.path, name);
        if (type == 'pdf') {
          await File(sources[i]).copy(dst);
        } else {
          await _saveImage(sources[i], dst);
        }
        pages.add(p.join(rel, name));
      }
    } catch (_) {
      if (await dir.exists()) await dir.delete(recursive: true);
      rethrow;
    }
    final now = DateTime.now();
    final doc = Doc(
      id: id,
      profileId: currentProfileId,
      title: title,
      category: category,
      tags: tags,
      note: note,
      type: type,
      pages: pages,
      expiry: expiry,
      createdAt: now,
      updatedAt: now,
    );
    docs.add(doc);
    await _save();
    notifyListeners();
    if (type != 'pdf') unawaited(indexDoc(doc));
    return doc;
  }

  /// Baca teks dari semua halaman foto agar isi berkas bisa dicari.
  Future<void> indexDoc(Doc doc) async {
    if (doc.isPdf || doc.offloaded || doc.pages.isEmpty) return;
    try {
      final parts = <String>[];
      for (final rel in doc.pages) {
        final f = fileOf(rel);
        if (!await f.exists()) continue;
        parts.add(await recognizeImage(f.path));
      }
      var text = parts.join('\n').trim();
      if (text.length > 20000) text = text.substring(0, 20000);
      doc.ocr = text;
      await _save();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> updateDoc(
    Doc doc, {
    required String title,
    required String category,
    required List<String> tags,
    required String note,
    required DateTime? expiry,
  }) async {
    doc.title = title;
    doc.category = category;
    doc.tags = tags;
    doc.note = note;
    doc.expiry = expiry;
    doc.updatedAt = DateTime.now();
    await _save();
    notifyListeners();
  }

  /// Ganti isi satu halaman foto (hasil crop/putar) dan kompres ulang.
  Future<void> replacePage(Doc doc, int index, String newSource) async {
    if (doc.isPdf || index < 0 || index >= doc.pages.length) return;
    final dst = fileOf(doc.pages[index]).path;
    await _saveImage(newSource, dst);
    doc.updatedAt = DateTime.now();
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    await _save();
    notifyListeners();
    unawaited(indexDoc(doc));
  }

  Future<void> deleteDoc(Doc doc) async {
    final dir = Directory(p.join(root.path, doc.profileId, doc.id));
    if (await dir.exists()) await dir.delete(recursive: true);
    pendingDriveTrash.addAll(doc.driveIds.values);
    docs.removeWhere((d) => d.id == doc.id);
    await _save();
    notifyListeners();
  }

  /// Putar satu halaman foto 90 derajat (seluruh gambar, tanpa memotong).
  /// Mengembalikan false jika gagal.
  Future<bool> rotatePage(Doc doc, int index) async {
    if (doc.isPdf || index < 0 || index >= doc.pages.length) return false;
    final dst = fileOf(doc.pages[index]);
    final out = await rotateImage90(dst.path);
    if (out == null) return false;
    await File(out).copy(dst.path);
    try {
      await File(out).delete();
    } catch (_) {}
    doc.updatedAt = DateTime.now();
    PaintingBinding.instance.imageCache
      ..clear()
      ..clearLiveImages();
    await _save();
    notifyListeners();
    unawaited(indexDoc(doc));
    return true;
  }

  // ---------- Hemat ruang ----------

  /// Gambar kecil untuk kartu. Jika salinan HP dihapus, pakai thumb.jpg.
  File previewOf(Doc d) => d.offloaded
      ? File(p.join(root.path, d.profileId, d.id, 'thumb.jpg'))
      : fileOf(d.pages.first);

  /// Boleh dihapus dari HP jika semua halaman sudah ada di Drive.
  bool canOffload(Doc d) =>
      !d.offloaded && !d.needsSync && d.pages.every((e) => d.driveIds.containsKey(e));

  Future<void> offload(Doc d) async {
    if (!canOffload(d)) return;
    if (!d.isPdf && d.pages.isNotEmpty) {
      try {
        await FlutterImageCompress.compressAndGetFile(
          fileOf(d.pages.first).path,
          p.join(root.path, d.profileId, d.id, 'thumb.jpg'),
          minWidth: 400,
          minHeight: 400,
          quality: 70,
          format: CompressFormat.jpeg,
        );
      } catch (_) {}
    }
    for (final rel in d.pages) {
      final f = fileOf(rel);
      if (await f.exists()) await f.delete();
    }
    d.offloaded = true;
    await _save();
    PaintingBinding.instance.imageCache.clear();
    notifyListeners();
  }

  Future<void> markLocalAgain(Doc d) async {
    d.offloaded = false;
    await _save();
    PaintingBinding.instance.imageCache.clear();
    notifyListeners();
  }

  // ---------- Sinkron Drive ----------

  Future<void> markSynced(Doc doc, Map<String, String> ids, String parent, DateTime at) async {
    if (!docs.any((d) => d.id == doc.id)) return;
    doc.driveIds = ids;
    doc.driveParent = parent;
    doc.syncedAt = at;
    await _save();
    notifyListeners();
  }

  Future<void> clearTrash(List<String> done) async {
    pendingDriveTrash.removeWhere(done.contains);
    await _save();
    notifyListeners();
  }

  /// Gabungkan profil dari cadangan (yang belum ada saja).
  Future<void> mergeProfiles(List<Profile> remote, {bool replaceEmptyDefault = false}) async {
    // HP baru: ganti profil kosong bawaan dengan profil dari Drive.
    if (replaceEmptyDefault && docs.isEmpty && profiles.length <= 1 && remote.isNotEmpty) {
      profiles = List<Profile>.of(remote);
      currentProfileId = profiles.first.id;
      await _save();
      notifyListeners();
      return;
    }
    for (final r in remote) {
      if (!profiles.any((e) => e.id == r.id)) profiles.add(r);
    }
    await _save();
    notifyListeners();
  }

  Future<void> addRestoredDoc(Doc doc) async {
    if (docs.any((d) => d.id == doc.id)) return;
    docs.add(doc);
    await _save();
    notifyListeners();
  }

  Future<int> storageBytes() async {
    var total = 0;
    try {
      await for (final e in root.list(recursive: true, followLinks: false)) {
        if (e is File) total += await e.length();
      }
    } catch (_) {}
    return total;
  }
}
