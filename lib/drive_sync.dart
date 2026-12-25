import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'models.dart';
import 'security.dart';
import 'storage.dart';
import 'vault.dart';

const String _scope = 'https://www.googleapis.com/auth/drive.file';
const String _api = 'https://www.googleapis.com/drive/v3';
const String _uploadApi = 'https://www.googleapis.com/upload/drive/v3';
const String kDriveRoot = 'Berkasku';
const String kMetaName = 'berkasku-data.json';
const String kVaultName = 'password-cadangan.enc';

class DriveHttpError implements Exception {
  DriveHttpError(this.code, this.body);
  final int code;
  final String body;
  @override
  String toString() => 'Drive $code';
}

class DriveAuthError implements Exception {
  @override
  String toString() => 'Belum login';
}

/// Sinkronisasi ke Google Drive pengguna sendiri.
/// Memakai izin drive.file: aplikasi hanya melihat file yang ia buat sendiri.
/// Struktur: Berkasku / <Profil> / <Kategori> / file, dan Berkasku / _sistem / data.
class DriveSync extends ChangeNotifier {
  DriveSync(this.store, this.sec);

  final Store store;
  final Security sec;
  final GoogleSignIn _gsi = GoogleSignIn(scopes: [_scope]);
  final http.Client _client = http.Client();

  GoogleSignInAccount? _account;
  bool enabled = false;
  bool syncing = false;

  /// Login pertama sedang berjalan: berkas dari Drive dipulihkan dulu sebelum
  /// sinkronisasi dimulai, supaya cadangan di Drive tidak tertimpa data kosong.
  bool initialPending = false;
  String? error;
  DateTime? lastSync;
  String? message;
  Map<String, String> _folders = {};

  late File _stateFile;
  Timer? _debounce;
  Timer? _periodic;

  String? get email => _account?.email;
  bool get connected => enabled && _account != null;

  int get pendingCount =>
      store.docs.where((d) => d.needsSync).length + store.pendingDriveTrash.length;

  Future<void> load() async {
    final base = await getApplicationDocumentsDirectory();
    _stateFile = File(p.join(base.path, 'berkasku', 'sync.json'));
    try {
      if (await _stateFile.exists()) {
        final j = jsonDecode(await _stateFile.readAsString()) as Map<String, dynamic>;
        enabled = (j['enabled'] as bool?) ?? false;
        initialPending = (j['initial'] as bool?) ?? false;
        lastSync = j['lastSync'] == null ? null : DateTime.tryParse(j['lastSync'] as String);
        _folders = ((j['folders'] as Map?) ?? const {})
            .map((k, v) => MapEntry(k.toString(), v.toString()));
      }
    } catch (_) {}
    if (enabled) {
      try {
        _account = await _gsi.signInSilently();
      } catch (_) {}
      if (_account == null) error = 'Perlu login Google lagi.';
    }
    store.addListener(_onStoreChange);
    _periodic = Timer.periodic(const Duration(minutes: 5), (_) => scheduleSync());
    scheduleSync();
  }

  Future<void> _saveState() async {
    try {
      await _stateFile.writeAsString(jsonEncode({
        'enabled': enabled,
        'initial': initialPending,
        'lastSync': lastSync?.toIso8601String(),
        'folders': _folders,
      }));
    } catch (_) {}
  }

  void _onStoreChange() {
    if (enabled && !syncing && (pendingCount > 0 || store.metaDirty)) scheduleSync();
  }

  void scheduleSync({Duration delay = const Duration(seconds: 4)}) {
    if (!enabled || initialPending) return;
    _debounce?.cancel();
    _debounce = Timer(delay, () {
      if (pendingCount > 0 || lastSync == null || store.metaDirty) syncNow();
    });
  }

  // ---------- Login ----------

  Future<bool> signIn({bool initial = false}) async {
    error = null;
    notifyListeners();
    try {
      final a = await sec.external(() => _gsi.signIn());
      if (a == null) return false;
      _account = a;
      enabled = true;
      initialPending = initial;
      await _saveState();
      notifyListeners();
      if (!initial) scheduleSync(delay: const Duration(seconds: 1));
      return true;
    } catch (e) {
      error = _explain(e);
      notifyListeners();
      return false;
    }
  }

  /// Dipanggil setelah pemulihan awal selesai: mulai sinkronisasi biasa.
  Future<void> finishInitial() async {
    initialPending = false;
    await _saveState();
    notifyListeners();
    scheduleSync(delay: const Duration(seconds: 1));
  }

  Future<void> signOut() async {
    initialPending = false;
    _debounce?.cancel();
    try {
      await _gsi.signOut();
    } catch (_) {}
    _account = null;
    enabled = false;
    error = null;
    _folders = {};
    await _saveState();
    notifyListeners();
  }

  String _explain(Object e) {
    final t = e.toString();
    if (e is DriveAuthError) return 'Perlu login Google lagi.';
    if (e is DriveHttpError) {
      if (e.code == 403) return 'Google Drive menolak akses (izin atau kuota). Coba hubungkan ulang.';
      if (e.code == 401) return 'Sesi Google habis. Hubungkan ulang.';
      return 'Google Drive error ${e.code}.';
    }
    if (t.contains('ApiException: 10') || t.contains('sign_in_failed')) {
      return 'Login Google ditolak. Pastikan APK dari rilis resmi dan email terdaftar sebagai Test user.';
    }
    if (t.contains('SocketException') || t.contains('TimeoutException') || t.contains('ClientException')) {
      return 'Tidak ada internet. Akan dicoba lagi otomatis.';
    }
    return 'Gagal: $t';
  }

  // ---------- Permintaan HTTP ----------

  Future<Map<String, String>> _headers({bool refresh = false}) async {
    var a = _account;
    a ??= await _gsi.signInSilently();
    if (a == null) throw DriveAuthError();
    _account = a;
    if (refresh) await a.clearAuthCache();
    return a.authHeaders;
  }

  Future<http.Response> _call(http.Request Function() make) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final req = make();
      req.headers.addAll(await _headers(refresh: attempt == 1));
      final streamed = await _client.send(req).timeout(const Duration(seconds: 90));
      final res = await http.Response.fromStream(streamed);
      if (res.statusCode == 401 && attempt == 0) continue;
      if (res.statusCode >= 400) throw DriveHttpError(res.statusCode, res.body);
      return res;
    }
    throw DriveAuthError();
  }

  http.Request _jsonReq(String method, Uri uri, [Object? body]) {
    final r = http.Request(method, uri);
    if (body != null) {
      r.headers['Content-Type'] = 'application/json; charset=UTF-8';
      r.body = jsonEncode(body);
    }
    return r;
  }

  Future<Map<String, dynamic>> _json(http.Request Function() make) async {
    final res = await _call(make);
    return jsonDecode(res.body) as Map<String, dynamic>;
  }

  String _esc(String s) => s.replaceAll('\\', '\\\\').replaceAll("'", "\\'");

  String _safe(String title) {
    final t = title.replaceAll(RegExp(r'[\\/:*?"<>|\n\r\t]'), '_').trim();
    return t.isEmpty ? 'berkas' : t;
  }

  // ---------- Folder dan file ----------

  Future<String?> _findId(String name, String parent, {bool folder = false}) async {
    final q = "name = '${_esc(name)}' and '$parent' in parents and trashed = false"
        "${folder ? " and mimeType = 'application/vnd.google-apps.folder'" : ''}";
    final uri = Uri.parse('$_api/files').replace(queryParameters: {
      'q': q,
      'fields': 'files(id)',
      'pageSize': '1',
      'spaces': 'drive',
    });
    final r = await _json(() => _jsonReq('GET', uri));
    final list = (r['files'] as List?) ?? const [];
    if (list.isEmpty) return null;
    return (list.first as Map)['id'] as String;
  }

  Future<String> _folder(String name, String parent, String cacheKey) async {
    final cached = _folders[cacheKey];
    if (cached != null) return cached;
    var id = await _findId(name, parent, folder: true);
    if (id == null) {
      final r = await _json(() => _jsonReq(
            'POST',
            Uri.parse('$_api/files?fields=id'),
            {
              'name': name,
              'mimeType': 'application/vnd.google-apps.folder',
              'parents': [parent],
            },
          ));
      id = r['id'] as String;
    }
    _folders[cacheKey] = id;
    return id;
  }

  Future<String> _rootFolder() => _folder(kDriveRoot, 'root', kDriveRoot);

  Future<String> _uploadFile({
    String? id,
    required String name,
    required String mime,
    required Uint8List bytes,
    String? parent,
    String? addParent,
    String? removeParent,
  }) async {
    final b = 'bk${DateTime.now().microsecondsSinceEpoch}';
    final meta = jsonEncode({
      'name': name,
      if (id == null && parent != null) 'parents': [parent],
    });
    final body = BytesBuilder(copy: false)
      ..add(utf8.encode(
          '--$b\r\nContent-Type: application/json; charset=UTF-8\r\n\r\n$meta\r\n'
          '--$b\r\nContent-Type: $mime\r\n\r\n'))
      ..add(bytes)
      ..add(utf8.encode('\r\n--$b--'));
    final data = body.takeBytes();
    final uri = Uri.parse('$_uploadApi/files${id == null ? '' : '/$id'}').replace(
      queryParameters: {
        'uploadType': 'multipart',
        'fields': 'id',
        if (addParent != null) 'addParents': addParent,
        if (removeParent != null) 'removeParents': removeParent,
      },
    );
    final res = await _call(() {
      final r = http.Request(id == null ? 'POST' : 'PATCH', uri);
      r.headers['Content-Type'] = 'multipart/related; boundary=$b';
      r.bodyBytes = data;
      return r;
    });
    return (jsonDecode(res.body) as Map<String, dynamic>)['id'] as String;
  }

  /// Simpan file bernama tetap di sebuah folder: timpa jika sudah ada.
  Future<void> _putNamed(String name, String mime, Uint8List bytes, String parent) async {
    final existing = await _findId(name, parent);
    if (existing != null) {
      try {
        await _uploadFile(id: existing, name: name, mime: mime, bytes: bytes);
        return;
      } on DriveHttpError catch (e) {
        if (e.code != 404) rethrow;
      }
    }
    await _uploadFile(name: name, mime: mime, bytes: bytes, parent: parent);
  }

  Future<Uint8List?> _getNamed(String name, String parent) async {
    final id = await _findId(name, parent);
    if (id == null) return null;
    final res = await _call(() => _jsonReq('GET', Uri.parse('$_api/files/$id?alt=media')));
    return res.bodyBytes;
  }

  Future<void> _trash(String id) async {
    await _call(() => _jsonReq('PATCH', Uri.parse('$_api/files/$id'), {'trashed': true}));
  }

  // ---------- Sinkron ----------

  Future<void> _syncDoc(Doc doc) async {
    Profile? profile;
    for (final e in store.profiles) {
      if (e.id == doc.profileId) profile = e;
    }
    if (profile == null) return;
    final started = DateTime.now();
    final root = await _rootFolder();
    final pf = await _folder(profile.name, root, '$kDriveRoot/${profile.name}');
    final cf = await _folder(doc.category, pf, '$kDriveRoot/${profile.name}/${doc.category}');
    final oldParent = doc.driveParent;
    final move = oldParent != null && oldParent != cf;
    final ids = Map<String, String>.from(doc.driveIds);
    final base = _safe(doc.title);

    for (var i = 0; i < doc.pages.length; i++) {
      final rel = doc.pages[i];
      final file = store.fileOf(rel);
      if (!await file.exists()) continue;
      final bytes = await file.readAsBytes();
      final name = doc.isPdf
          ? '$base.pdf'
          : (doc.pages.length > 1 ? '${base}_${i + 1}.jpg' : '$base.jpg');
      final mime = doc.isPdf ? 'application/pdf' : 'image/jpeg';
      final existing = ids[rel];
      String id;
      if (existing != null) {
        try {
          id = await _uploadFile(
            id: existing,
            name: name,
            mime: mime,
            bytes: bytes,
            addParent: move ? cf : null,
            removeParent: move ? oldParent : null,
          );
        } on DriveHttpError catch (e) {
          if (e.code != 404) rethrow;
          id = await _uploadFile(name: name, mime: mime, bytes: bytes, parent: cf);
        }
      } else {
        id = await _uploadFile(name: name, mime: mime, bytes: bytes, parent: cf);
      }
      ids[rel] = id;
    }
    await store.markSynced(doc, ids, cf, started);
  }

  Future<void> _syncMeta() async {
    final root = await _rootFolder();
    final sys = await _folder('_sistem', root, '$kDriveRoot/_sistem');
    final data = utf8.encode(jsonEncode({
      'v': 1,
      'savedAt': DateTime.now().toIso8601String(),
      'profiles': store.profiles.map((e) => e.toJson()).toList(),
      'categories': customCategories.map((e) => e.toJson()).toList(),
      'docs': store.docs.map((e) {
        final j = e.toJson();
        j.remove('ocr'); // teks hasil baca tidak diunggah
        return j;
      }).toList(),
    }));
    await _putNamed(kMetaName, 'application/json', Uint8List.fromList(data), sys);
  }

  Future<void> syncNow() async {
    if (syncing || !enabled) return;
    syncing = true;
    error = null;
    message = null;
    notifyListeners();
    try {
      var work = 0;
      final done = <String>[];
      for (final id in List<String>.from(store.pendingDriveTrash)) {
        try {
          await _trash(id);
          done.add(id);
        } on DriveHttpError catch (e) {
          if (e.code == 404 || e.code == 403) {
            done.add(id);
          } else {
            rethrow;
          }
        }
      }
      if (done.isNotEmpty) {
        await store.clearTrash(done);
        work++;
      }
      for (final d in store.docs.where((d) => d.needsSync).toList()) {
        await _syncDoc(d);
        work++;
      }
      if (work > 0 || lastSync == null || store.metaDirty) {
        await _syncMeta();
        await store.clearMetaDirty();
      }
      lastSync = DateTime.now();
      await _saveState();
    } catch (e) {
      if (e is DriveHttpError && e.code == 404) _folders = {};
      error = _explain(e);
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  // ---------- Pulihkan ----------

  /// Ambil berkas dari Drive yang belum ada di HP ini. Mengembalikan pesan hasil.
  Future<String> restoreFiles({bool replaceEmptyDefault = false}) async {
    if (syncing || !enabled) return 'Sedang sibuk.';
    syncing = true;
    error = null;
    notifyListeners();
    try {
      final root = await _rootFolder();
      final sys = await _folder('_sistem', root, '$kDriveRoot/_sistem');
      final data = await _getNamed(kMetaName, sys);
      if (data == null) return 'Belum ada cadangan di Drive.';
      final j = jsonDecode(utf8.decode(data)) as Map<String, dynamic>;
      final profiles = ((j['profiles'] as List?) ?? const [])
          .map((e) => Profile.fromJson(e as Map<String, dynamic>))
          .toList();
      final docs = ((j['docs'] as List?) ?? const [])
          .map((e) => Doc.fromJson(e as Map<String, dynamic>))
          .toList();
      final cats = ((j['categories'] as List?) ?? const [])
          .map((e) => DocCategory.fromJson(e as Map<String, dynamic>))
          .toList();
      await store.mergeCategories(cats);
      await store.mergeProfiles(profiles, replaceEmptyDefault: replaceEmptyDefault);
      var added = 0;
      var failed = 0;
      for (final d in docs) {
        if (store.docById(d.id) != null) continue;
        try {
          for (final rel in d.pages) {
            final id = d.driveIds[rel];
            if (id == null) throw const FormatException('tidak ada di Drive');
            final res = await _call(() => _jsonReq('GET', Uri.parse('$_api/files/$id?alt=media')));
            final f = store.fileOf(rel);
            await f.parent.create(recursive: true);
            await f.writeAsBytes(res.bodyBytes, flush: true);
          }
          d.syncedAt = DateTime.now();
          d.offloaded = false;
          await store.addRestoredDoc(d);
          unawaited(store.indexDoc(d));
          added++;
        } catch (e) {
          if (e is DriveAuthError) rethrow;
          failed++;
        }
      }
      if (added == 0 && failed == 0) return 'Semua berkas sudah ada di HP ini.';
      return '$added berkas dipulihkan${failed > 0 ? ', $failed gagal' : ''}.';
    } catch (e) {
      error = _explain(e);
      return error!;
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  /// Unduh kembali halaman berkas yang salinannya sudah dihapus dari HP.
  /// Mengembalikan null jika berhasil, atau pesan kesalahan.
  Future<String?> fetchDoc(Doc d) async {
    if (!enabled || _account == null) return 'Hubungkan Google Drive dulu untuk membuka berkas ini.';
    try {
      for (final rel in d.pages) {
        final id = d.driveIds[rel];
        if (id == null) return 'Berkas tidak ditemukan di Drive.';
        final res = await _call(() => _jsonReq('GET', Uri.parse('$_api/files/$id?alt=media')));
        final f = store.fileOf(rel);
        await f.parent.create(recursive: true);
        await f.writeAsBytes(res.bodyBytes, flush: true);
      }
      await store.markLocalAgain(d);
      return null;
    } on DriveHttpError catch (e) {
      if (e.code == 404) return 'File ini sudah tidak ada di Drive.';
      return _explain(e);
    } catch (e) {
      return _explain(e);
    }
  }

  // ---------- Password terenkripsi ----------

  Future<void> uploadVaultBackup(Uint8List encrypted) async {
    final root = await _rootFolder();
    final sys = await _folder('_sistem', root, '$kDriveRoot/_sistem');
    await _putNamed(kVaultName, 'application/octet-stream', encrypted, sys);
  }

  Future<Uint8List?> downloadVaultBackup() async {
    final root = await _rootFolder();
    final sys = await _folder('_sistem', root, '$kDriveRoot/_sistem');
    return _getNamed(kVaultName, sys);
  }

  String explain(Object e) => _explain(e);

  @override
  void dispose() {
    _debounce?.cancel();
    _periodic?.cancel();
    _client.close();
    super.dispose();
  }
}

/// Mencadangkan password (terenkripsi) ke Drive secara otomatis setiap ada perubahan.
/// Kata sandi cadangan disimpan di penyimpanan aman HP.
class VaultAutoBackup {
  VaultAutoBackup(this.vault, this.drive, this.sec) {
    vault.addListener(() {
      _dirty = true;
      schedule();
    });
  }

  final Vault vault;
  final DriveSync drive;
  final Security sec;
  Timer? _timer;
  bool _dirty = false;
  bool _running = false;

  /// Tandai perlu cadangan (mis. setelah kata sandi cadangan baru dibuat).
  void markDirty() {
    _dirty = true;
    schedule(delay: const Duration(seconds: 2));
  }

  void schedule({Duration delay = const Duration(seconds: 20)}) {
    _timer?.cancel();
    _timer = Timer(delay, _run);
  }

  /// Jalankan sekarang jika ada yang belum tercadang (mis. saat aplikasi ke latar).
  void flush() {
    if (_dirty) {
      _timer?.cancel();
      _run();
    }
  }

  Future<void> _run() async {
    final pass = sec.vaultPass;
    if (!_dirty || _running || pass == null || !drive.connected || !vault.ready) return;
    _running = true;
    try {
      final data = await vault.exportEncrypted(pass);
      await drive.uploadVaultBackup(data);
      _dirty = false;
    } catch (_) {
      // Gagal (mis. offline): coba lagi nanti.
      schedule(delay: const Duration(minutes: 2));
    } finally {
      _running = false;
    }
  }
}
