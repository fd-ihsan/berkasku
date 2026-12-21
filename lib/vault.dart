import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'storage.dart' show newId;

const List<String> kPasswordGroups = [
  'Email',
  'Media sosial',
  'Website',
  'Aplikasi',
  'Bank & dompet',
  'Lainnya',
];

IconData groupIcon(String group) {
  switch (group) {
    case 'Email':
      return Icons.mail_outline;
    case 'Media sosial':
      return Icons.groups_outlined;
    case 'Website':
      return Icons.language;
    case 'Aplikasi':
      return Icons.apps;
    case 'Bank & dompet':
      return Icons.account_balance_wallet_outlined;
    default:
      return Icons.key_outlined;
  }
}

const List<Color> _kAvatarColors = [
  Color(0xFF2563EB),
  Color(0xFF7C3AED),
  Color(0xFF059669),
  Color(0xFFEA580C),
  Color(0xFFDC2626),
  Color(0xFF0891B2),
  Color(0xFFCA8A04),
  Color(0xFFDB2777),
];

/// Warna tetap untuk sebuah nama (agar avatar tiap layanan selalu sama).
Color colorForText(String text) {
  var h = 0;
  for (final c in text.toLowerCase().codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return _kAvatarColors[h % _kAvatarColors.length];
}

class PasswordEntry {
  PasswordEntry({
    required this.id,
    required this.profileId,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    this.username = '',
    this.password = '',
    this.url = '',
    this.note = '',
    this.group = 'Lainnya',
    this.favorite = false,
  });

  final String id;
  final String profileId;
  String title;
  String username;
  String password;
  String url;
  String note;
  String group;
  bool favorite;
  final DateTime createdAt;
  DateTime updatedAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'title': title,
        'username': username,
        'password': password,
        'url': url,
        'note': note,
        'group': group,
        'favorite': favorite,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory PasswordEntry.fromJson(Map<String, dynamic> j) => PasswordEntry(
        id: j['id'] as String,
        profileId: j['profileId'] as String,
        title: (j['title'] as String?) ?? '',
        username: (j['username'] as String?) ?? '',
        password: (j['password'] as String?) ?? '',
        url: (j['url'] as String?) ?? '',
        note: (j['note'] as String?) ?? '',
        group: (j['group'] as String?) ?? 'Lainnya',
        favorite: (j['favorite'] as bool?) ?? false,
        createdAt: DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse((j['updatedAt'] as String?) ?? '') ?? DateTime.now(),
      );
}

/// Brankas password: semua data dienkripsi AES-256-GCM.
/// Kunci acak dibuat sekali dan disimpan di penyimpanan aman Android (Keystore).
class Vault extends ChangeNotifier {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  final AesGcm _algo = AesGcm.with256bits();

  late File _file;
  SecretKey? _key;
  List<PasswordEntry> entries = [];

  /// Terisi jika brankas tidak bisa dibuka. Dalam keadaan ini data tidak
  /// akan pernah ditimpa agar tidak hilang permanen.
  String? loadError;

  bool get ready => loadError == null && _key != null;

  Future<void> load() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'berkasku'));
    await dir.create(recursive: true);
    _file = File(p.join(dir.path, 'vault.enc'));
    try {
      var keyB64 = await _storage.read(key: 'vault_key');
      if (keyB64 == null) {
        if (await _file.exists()) {
          loadError = 'Kunci pembuka data password tidak ditemukan di HP ini.';
          return;
        }
        final rnd = Random.secure();
        keyB64 = base64Encode(List<int>.generate(32, (_) => rnd.nextInt(256)));
        await _storage.write(key: 'vault_key', value: keyB64);
      }
      _key = SecretKey(base64Decode(keyB64));
      if (await _file.exists()) {
        final data = await _file.readAsBytes();
        final box = SecretBox.fromConcatenation(data, nonceLength: 12, macLength: 16);
        final clear = await _algo.decrypt(box, secretKey: _key!);
        final j = jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
        entries = ((j['entries'] as List?) ?? const [])
            .map((e) => PasswordEntry.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (e) {
      loadError = 'Data password tidak bisa dibuka.';
    }
  }

  Future<void> _save() async {
    final key = _key;
    if (key == null || loadError != null) {
      throw StateError('Brankas password belum siap');
    }
    final clear = utf8.encode(jsonEncode({
      'v': 1,
      'entries': entries.map((e) => e.toJson()).toList(),
    }));
    final box = await _algo.encrypt(clear, secretKey: key);
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsBytes(box.concatenation(), flush: true);
    await tmp.rename(_file.path);
  }

  int countFor(String profileId) => entries.where((e) => e.profileId == profileId).length;

  PasswordEntry? byId(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  /// Cari di judul, username, alamat, dan catatan (password tidak ikut dicari).
  List<PasswordEntry> search(String profileId, String query, String? group) {
    final words =
        query.trim().toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final list = entries.where((e) {
      if (e.profileId != profileId) return false;
      if (group != null && e.group != group) return false;
      if (words.isEmpty) return true;
      final hay = '${e.title} ${e.username} ${e.url} ${e.note} ${e.group}'.toLowerCase();
      return words.every((w) => hay.contains(w));
    }).toList();
    list.sort((a, b) {
      if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return list;
  }

  PasswordEntry newEntry(String profileId, String title) {
    final now = DateTime.now();
    return PasswordEntry(
      id: newId(),
      profileId: profileId,
      title: title,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> add(PasswordEntry e) async {
    entries.add(e);
    try {
      await _save();
    } catch (_) {
      entries.remove(e);
      rethrow;
    }
    notifyListeners();
  }

  Future<void> update(PasswordEntry e) async {
    e.updatedAt = DateTime.now();
    await _save();
    notifyListeners();
  }

  Future<void> delete(PasswordEntry e) async {
    final index = entries.indexOf(e);
    entries.remove(e);
    try {
      await _save();
    } catch (_) {
      if (index >= 0) entries.insert(index, e);
      rethrow;
    }
    notifyListeners();
  }

  Future<int> addMany(List<PasswordEntry> list) async {
    if (list.isEmpty) return 0;
    entries.addAll(list);
    try {
      await _save();
    } catch (_) {
      for (final e in list) {
        entries.remove(e);
      }
      rethrow;
    }
    notifyListeners();
    return list.length;
  }

  // ---------- Cadangan terenkripsi (untuk Google Drive) ----------

  Future<SecretKey> _derive(String pass, List<int> salt) {
    final kdf = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 120000, bits: 256);
    return kdf.deriveKeyFromPassword(password: pass, nonce: salt);
  }

  /// Hasil: 'BKV1' + garam(16) + nonce(12) + data + mac(16). Kuncinya dari kata sandi cadangan.
  Future<Uint8List> exportEncrypted(String pass) async {
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    final key = await _derive(pass, salt);
    final clear = utf8.encode(jsonEncode({
      'v': 1,
      'entries': entries.map((e) => e.toJson()).toList(),
    }));
    final box = await _algo.encrypt(clear, secretKey: key);
    return Uint8List.fromList([...utf8.encode('BKV1'), ...salt, ...box.concatenation()]);
  }

  /// Menambahkan password dari cadangan yang belum ada (berdasarkan id)
  /// dan profilnya ada di HP ini. Melempar jika kata sandi salah.
  Future<ImportCounts> importEncrypted(Uint8List data, String pass, Set<String> validProfiles) async {
    if (!ready) throw StateError('Brankas password belum siap');
    if (data.length < 4 + 16 + 12 + 16 || utf8.decode(data.sublist(0, 4), allowMalformed: true) != 'BKV1') {
      throw const FormatException('Bukan file cadangan Berkasku');
    }
    final salt = data.sublist(4, 20);
    final key = await _derive(pass, salt);
    final List<int> clear;
    try {
      final box = SecretBox.fromConcatenation(data.sublist(20), nonceLength: 12, macLength: 16);
      clear = await _algo.decrypt(box, secretKey: key);
    } catch (_) {
      throw const FormatException('Kata sandi cadangan salah');
    }
    final j = jsonDecode(utf8.decode(clear)) as Map<String, dynamic>;
    final remote = ((j['entries'] as List?) ?? const [])
        .map((e) => PasswordEntry.fromJson(e as Map<String, dynamic>))
        .toList();
    final fresh = <PasswordEntry>[];
    var noProfile = 0;
    for (final e in remote) {
      if (byId(e.id) != null) continue;
      if (!validProfiles.contains(e.profileId)) {
        noProfile++;
        continue;
      }
      fresh.add(e);
    }
    await addMany(fresh);
    return ImportCounts(fresh.length, noProfile);
  }

  /// Hapus data password milik profil yang sudah dihapus.
  Future<void> pruneProfiles(Set<String> validIds) async {
    if (!ready) return;
    final before = entries.length;
    entries.removeWhere((e) => !validIds.contains(e.profileId));
    if (entries.length != before) {
      await _save();
      notifyListeners();
    }
  }
}

/// Pembuat password acak yang kuat (tanpa huruf/angka yang mirip: l, I, O, 0, 1).
String generatePassword({
  int length = 16,
  bool upper = true,
  bool digits = true,
  bool symbols = true,
}) {
  const lower = 'abcdefghijkmnopqrstuvwxyz';
  const up = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
  const dg = '23456789';
  const sy = '!@#\$%^&*-_=+?';
  final pools = <String>[lower, if (upper) up, if (digits) dg, if (symbols) sy];
  final rnd = Random.secure();
  final chars = <String>[for (final pool in pools) pool[rnd.nextInt(pool.length)]];
  final all = pools.join();
  while (chars.length < length) {
    chars.add(all[rnd.nextInt(all.length)]);
  }
  chars.shuffle(rnd);
  return chars.join();
}

class ImportResult {
  ImportResult(this.entries, this.skipped);
  final List<PasswordEntry> entries;
  final int skipped;
}

/// Baca teks tempelan: satu baris satu akun.
/// Pemisah boleh koma, tab, atau tanda | . Urutan kolom:
/// nama, username/email, password, alamat (opsional), catatan (opsional).
ImportResult parsePasswordImport(String text, String profileId) {
  final out = <PasswordEntry>[];
  var skipped = 0;
  final lines = text.split(RegExp(r'\r?\n')).where((l) => l.trim().isNotEmpty).toList();
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    final delimiter = line.contains('\t') ? '\t' : (line.contains('|') ? '|' : ',');
    final cells = line
        .split(delimiter)
        .map((c) => c.trim().replaceAll(RegExp(r'^"|"$'), ''))
        .toList();
    if (i == 0) {
      final low = line.toLowerCase();
      final looksLikeHeader = (low.contains('password') || low.contains('sandi')) &&
          (low.contains('username') || low.contains('nama') || low.contains('name'));
      if (looksLikeHeader) continue;
    }
    if (cells.length < 2 || cells[0].isEmpty) {
      skipped++;
      continue;
    }
    final now = DateTime.now();
    String cell(int n) => n < cells.length ? cells[n] : '';
    out.add(PasswordEntry(
      id: newId(),
      profileId: profileId,
      title: cells[0],
      username: cell(1),
      password: cell(2),
      url: cell(3),
      note: cell(4),
      createdAt: now,
      updatedAt: now,
    ));
  }
  return ImportResult(out, skipped);
}

class ImportCounts {
  ImportCounts(this.added, this.skippedNoProfile);
  final int added;
  final int skippedNoProfile;
}
