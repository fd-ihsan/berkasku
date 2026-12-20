import 'package:flutter/material.dart';

import '../vault.dart';
import '../widgets/common.dart';
import 'password_edit_screen.dart';

class PasswordDetailScreen extends StatefulWidget {
  const PasswordDetailScreen({super.key, required this.vault, required this.id});

  final Vault vault;
  final String id;

  @override
  State<PasswordDetailScreen> createState() => _PasswordDetailScreenState();
}

class _PasswordDetailScreenState extends State<PasswordDetailScreen> {
  bool _show = false;

  Future<void> _delete(PasswordEntry e) async {
    final ok = await confirmDialog(
      context,
      title: 'Hapus password?',
      message: '"${e.title}" akan dihapus permanen.',
      yes: 'Hapus',
      danger: true,
    );
    if (!ok) return;
    try {
      await widget.vault.delete(e);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) snack(context, 'Gagal menghapus');
    }
  }

  Future<void> _toggleFav(PasswordEntry e) async {
    e.favorite = !e.favorite;
    try {
      await widget.vault.update(e);
    } catch (_) {
      e.favorite = !e.favorite;
      if (mounted) snack(context, 'Gagal menyimpan');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.vault,
      builder: (context, _) {
        final e = widget.vault.byId(widget.id);
        if (e == null) return const Scaffold(body: SizedBox.shrink());
        final color = colorForText(e.title);
        return Scaffold(
          appBar: AppBar(
            title: Text(e.title, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: 'Favorit',
                icon: Icon(e.favorite ? Icons.star : Icons.star_border),
                onPressed: () => _toggleFav(e),
              ),
              IconButton(
                tooltip: 'Ubah',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        PasswordEditScreen(vault: widget.vault, profileId: e.profileId, entry: e),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Hapus',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(e),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: color.withValues(alpha: 0.15),
                    foregroundColor: color,
                    child: Icon(groupIcon(e.group)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(e.title, style: Theme.of(context).textTheme.titleLarge),
                        Text(e.group, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (e.username.isNotEmpty)
                _Field(
                  label: 'Username / email',
                  value: e.username,
                  onCopy: () => copySecret(context, e.username, label: 'Username', secret: false),
                ),
              if (e.password.isNotEmpty)
                _Field(
                  label: 'Password',
                  value: _show ? e.password : '••••••••••',
                  mono: _show,
                  onToggle: () => setState(() => _show = !_show),
                  shown: _show,
                  onCopy: () => copySecret(context, e.password, label: 'Password'),
                ),
              if (e.url.isNotEmpty)
                _Field(
                  label: 'Alamat',
                  value: e.url,
                  onCopy: () => copySecret(context, e.url, label: 'Alamat', secret: false),
                ),
              if (e.note.isNotEmpty) _Field(label: 'Catatan', value: e.note),
              const SizedBox(height: 8),
              Text(
                'Diubah ${fmtDate(e.updatedAt)}',
                style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.label,
    required this.value,
    this.onCopy,
    this.onToggle,
    this.shown = false,
    this.mono = false,
  });

  final String label;
  final String value;
  final VoidCallback? onCopy;
  final VoidCallback? onToggle;
  final bool shown;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      elevation: 0,
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 2),
                  SelectableText(
                    value,
                    style: TextStyle(fontSize: 16, fontFamily: mono ? 'monospace' : null),
                  ),
                ],
              ),
            ),
            if (onToggle != null)
              IconButton(
                tooltip: shown ? 'Sembunyikan' : 'Tampilkan',
                icon: Icon(shown ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                onPressed: onToggle,
              ),
            if (onCopy != null)
              IconButton(
                tooltip: 'Salin',
                icon: const Icon(Icons.copy_outlined),
                onPressed: onCopy,
              ),
          ],
        ),
      ),
    );
  }
}
