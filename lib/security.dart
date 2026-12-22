import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

enum PinResult { ok, wrong, locked }

class Security extends ChangeNotifier {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  final LocalAuthentication _auth = LocalAuthentication();

  String? _salt;
  String? _hash;
  bool biometricOn = false;

  /// Layar sambutan (tawaran buat PIN) sudah pernah ditampilkan.
  bool setupSeen = false;
  int _fails = 0;
  DateTime? _lockedUntil;

  /// Izinkan screenshot dan rekam layar (default mati, layar diblokir).
  static const MethodChannel _screenChannel = MethodChannel('id.ihsan.berkasku/secure');
  bool allowScreenshots = false;

  Future<void> _applyScreenFlag() async {
    try {
      await _screenChannel.invokeMethod<void>('setSecure', {'on': !allowScreenshots});
    } catch (_) {}
  }

  Future<void> setAllowScreenshots(bool v) async {
    allowScreenshots = v;
    await _storage.write(key: 'allow_ss', value: v ? '1' : '0');
    await _applyScreenFlag();
    notifyListeners();
  }

  /// Tampilan daftar berkas: false = daftar ke bawah, true = 2 kotak per baris.
  bool gridView = false;

  Future<void> setGridView(bool v) async {
    gridView = v;
    await _storage.write(key: 'grid_view', value: v ? '1' : '0');
    notifyListeners();
  }

  /// Kata sandi cadangan password (untuk cadangan otomatis ke Google Drive).
  String? vaultPass;
  bool get hasVaultPass => vaultPass != null && vaultPass!.isNotEmpty;

  Future<void> setVaultPass(String v) async {
    vaultPass = v;
    await _storage.write(key: 'vault_pass', value: v);
    notifyListeners();
  }

  /// Pengingat masa berlaku berkas (notifikasi).
  bool remindersOn = true;
  bool notifAsked = false;

  Future<void> setRemindersOn(bool on) async {
    remindersOn = on;
    await _storage.write(key: 'remind', value: on ? '1' : '0');
    notifyListeners();
  }

  Future<void> markNotifAsked() async {
    notifAsked = true;
    await _storage.write(key: 'notif_asked', value: '1');
  }

  /// Lama aplikasi boleh ditinggalkan sebelum PIN diminta lagi (menit).
  static const lockChoices = [1, 5, 10, 30];
  int lockMinutes = 5;
  Duration get lockAfter => Duration(minutes: lockMinutes);

  Future<void> setLockMinutes(int m) async {
    lockMinutes = m;
    await _storage.write(key: 'lock_min', value: '$m');
    notifyListeners();
  }

  /// True saat aplikasi sengaja membuka layar lain (kamera, pemilih file),
  /// agar kunci otomatis tidak menyala saat kembali.
  bool externalActive = false;

  bool get hasPin => _hash != null && _salt != null;

  Duration get lockRemaining {
    final u = _lockedUntil;
    if (u == null) return Duration.zero;
    final d = u.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }

  Future<void> load() async {
    try {
      _salt = await _storage.read(key: 'pin_salt');
      _hash = await _storage.read(key: 'pin_hash');
      biometricOn = (await _storage.read(key: 'bio')) == '1';
      setupSeen = (await _storage.read(key: 'setup_seen')) == '1';
      allowScreenshots = (await _storage.read(key: 'allow_ss')) == '1';
      if (allowScreenshots) await _applyScreenFlag();
      remindersOn = (await _storage.read(key: 'remind')) != '0';
      gridView = (await _storage.read(key: 'grid_view')) == '1';
      vaultPass = await _storage.read(key: 'vault_pass');
      notifAsked = (await _storage.read(key: 'notif_asked')) == '1';
      final lm = int.tryParse(await _storage.read(key: 'lock_min') ?? '') ?? 5;
      lockMinutes = lockChoices.contains(lm) ? lm : 5;
      _fails = int.tryParse(await _storage.read(key: 'fails') ?? '0') ?? 0;
      final u = await _storage.read(key: 'until');
      _lockedUntil =
          u == null ? null : DateTime.fromMillisecondsSinceEpoch(int.tryParse(u) ?? 0);
    } catch (_) {
      // Penyimpanan aman rusak (mis. setelah restore): anggap belum ada PIN.
      _salt = null;
      _hash = null;
      biometricOn = false;
      try {
        for (final k in ['pin_salt', 'pin_hash', 'bio', 'setup_seen', 'fails', 'until', 'lock_min', 'remind', 'notif_asked', 'allow_ss']) {
          await _storage.delete(key: k);
        }
      } catch (_) {}
    }
  }

  String _hashPin(String pin, String salt) {
    final hmac = Hmac(sha256, utf8.encode(salt));
    List<int> d = utf8.encode(pin);
    for (var i = 0; i < 20000; i++) {
      d = hmac.convert(d).bytes;
    }
    return base64Encode(d);
  }

  Future<void> markSetupSeen() async {
    setupSeen = true;
    await _storage.write(key: 'setup_seen', value: '1');
    notifyListeners();
  }

  Future<void> setPin(String pin) async {
    final rnd = Random.secure();
    final salt = base64Encode(List<int>.generate(16, (_) => rnd.nextInt(256)));
    final hash = _hashPin(pin, salt);
    await _storage.write(key: 'pin_salt', value: salt);
    await _storage.write(key: 'pin_hash', value: hash);
    _salt = salt;
    _hash = hash;
    _fails = 0;
    _lockedUntil = null;
    await _storage.write(key: 'fails', value: '0');
    await _storage.delete(key: 'until');
    await markSetupSeen();
  }

  Future<PinResult> verify(String pin) async {
    if (lockRemaining > Duration.zero) return PinResult.locked;
    final salt = _salt;
    final hash = _hash;
    if (salt == null || hash == null) return PinResult.wrong;
    if (_hashPin(pin, salt) == hash) {
      _fails = 0;
      _lockedUntil = null;
      await _storage.write(key: 'fails', value: '0');
      await _storage.delete(key: 'until');
      return PinResult.ok;
    }
    _fails++;
    await _storage.write(key: 'fails', value: '$_fails');
    if (_fails >= 5) {
      final secs = min(30 * (_fails - 4), 600);
      _lockedUntil = DateTime.now().add(Duration(seconds: secs));
      await _storage.write(
          key: 'until', value: '${_lockedUntil!.millisecondsSinceEpoch}');
      return PinResult.locked;
    }
    return PinResult.wrong;
  }

  Future<void> removePin() async {
    for (final k in ['pin_salt', 'pin_hash', 'bio', 'fails', 'until']) {
      await _storage.delete(key: k);
    }
    _salt = null;
    _hash = null;
    biometricOn = false;
    _fails = 0;
    _lockedUntil = null;
    notifyListeners();
  }

  // ---------- Sidik jari / wajah ----------

  Future<bool> canUseBiometric() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      if (!await _auth.canCheckBiometrics) return false;
      final list = await _auth.getAvailableBiometrics();
      return list.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateBiometric() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Buka Berkasku',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
    } catch (_) {
      return false;
    }
  }

  Future<void> setBiometric(bool on) async {
    if (on && !hasPin) return;
    biometricOn = on;
    await _storage.write(key: 'bio', value: on ? '1' : '0');
    notifyListeners();
  }

  /// Jalankan aksi yang membuka layar eksternal tanpa memicu kunci otomatis.
  Future<T> external<T>(Future<T> Function() action) async {
    externalActive = true;
    try {
      return await action();
    } finally {
      externalActive = false;
    }
  }
}
