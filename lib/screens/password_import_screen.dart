import 'package:flutter/material.dart';

import '../vault.dart';
import '../widgets/common.dart';

/// Impor banyak password sekaligus dari teks tempelan.
class PasswordImportScreen extends StatefulWidget {
  const PasswordImportScreen({super.key, required this.vault, required this.profileId});

  final Vault vault;
  final String profileId;

  @override
  State<PasswordImportScreen> createState() => _PasswordImportScreenState();
}

class _PasswordImportScreenState extends State<PasswordImportScreen> {
  final _text = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _import() async {
    final r = parsePasswordImport(_text.text, widget.profileId);
    if (r.entries.isEmpty) {
      snack(context, 'Tidak ada baris yang bisa dibaca');
      return;
    }
    setState(() => _busy = true);
    try {
      final n = await widget.vault.addMany(r.entries);
      if (!mounted) return;
      Navigator.pop(context);
      snack(context, r.skipped == 0 ? '$n password diimpor' : '$n diimpor, ${r.skipped} baris dilewati');
    } catch (_) {
      if (mounted) {
        setState(() => _busy = false);
        snack(context, 'Gagal menyimpan');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Impor dari teks')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Satu baris satu akun. Pemisah: koma, tab, atau tanda |\n'
            'Urutan: nama, username, password, alamat, catatan',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'Gmail, saya@gmail.com, rahasia123\nInstagram | saya_ig | abc456 | instagram.com',
              style: TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            minLines: 8,
            maxLines: 14,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
              hintText: 'Tempel di sini',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _import, child: const Text('Impor')),
          const SizedBox(height: 8),
          Text(
            'Setelah selesai, hapus teks asli dari catatan/chat tempat Anda menyalinnya.',
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
