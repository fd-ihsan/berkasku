import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

/// Versi aplikasi ini. Samakan dengan `version:` di pubspec.yaml.
const String kAppVersion = '0.7.2';

const String kRepo = 'fd-ihsan/berkasku';

List<int> _parse(String v) {
  final clean = v.trim().replaceFirst(RegExp(r'^[vV]'), '').split(RegExp(r'[+-]')).first;
  return clean.split('.').map((e) => int.tryParse(e) ?? 0).toList();
}

bool isNewerVersion(String latest, String current) {
  final a = _parse(latest);
  final b = _parse(current);
  for (var i = 0; i < 3; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x > y;
  }
  return false;
}

/// Mengecek rilis terbaru di GitHub dan membuka halaman unduhnya.
class Updater extends ChangeNotifier {
  String? latest;
  String? url;
  String? notes;
  bool checking = false;
  bool checkedOnce = false;
  String? error;

  bool get hasUpdate => latest != null && isNewerVersion(latest!, kAppVersion);

  Future<void> check() async {
    if (checking) return;
    checking = true;
    error = null;
    notifyListeners();
    try {
      final res = await http.get(
        Uri.parse('https://api.github.com/repos/$kRepo/releases/latest'),
        headers: {'Accept': 'application/vnd.github+json'},
      ).timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final j = jsonDecode(res.body) as Map<String, dynamic>;
        latest = (j['tag_name'] as String?)?.replaceFirst(RegExp(r'^[vV]'), '');
        url = j['html_url'] as String?;
        final body = (j['body'] as String?) ?? '';
        notes = body.length > 300 ? '${body.substring(0, 300)}...' : body;
      } else if (res.statusCode == 404) {
        latest = null;
      } else {
        error = 'Gagal mengecek (kode ${res.statusCode}).';
      }
      checkedOnce = true;
    } catch (_) {
      error = 'Tidak bisa mengecek. Periksa internet.';
    } finally {
      checking = false;
      notifyListeners();
    }
  }

  /// Cek diam-diam sekali saat aplikasi dibuka.
  void checkSoon() {
    Future<void>.delayed(const Duration(seconds: 8), () {
      if (!checkedOnce) check();
    });
  }

  Future<bool> openDownload() async {
    final u = url ?? 'https://github.com/$kRepo/releases';
    try {
      return await launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }
}
