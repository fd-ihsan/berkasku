import 'package:flutter/material.dart';

import '../vault.dart';
import '../widgets/common.dart';

/// Tambah atau ubah satu password. [entry] null = tambah baru.
class PasswordEditScreen extends StatefulWidget {
  const PasswordEditScreen({super.key, required this.vault, required this.profileId, this.entry});

  final Vault vault;
  final String profileId;
  final PasswordEntry? entry;

  @override
  State<PasswordEditScreen> createState() => _PasswordEditScreenState();
}

class _PasswordEditScreenState extends State<PasswordEditScreen> {
  late final _title = TextEditingController(text: widget.entry?.title ?? '');
  late final _user = TextEditingController(text: widget.entry?.username ?? '');
  late final _pass = TextEditingController(text: widget.entry?.password ?? '');
  late final _url = TextEditingController(text: widget.entry?.url ?? '');
  late final _note = TextEditingController(text: widget.entry?.note ?? '');
  late String _group = widget.entry?.group ?? 'Lainnya';
  bool _hide = true;
  bool _saving = false;
  String? _titleError;

  @override
  void dispose() {
    for (final c in [_title, _user, _pass, _url, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _titleError = 'Isi nama dulu');
      return;
    }
    setState(() => _saving = true);
    try {
      final e = widget.entry ?? widget.vault.newEntry(widget.profileId, title);
      e.title = title;
      e.username = _user.text.trim();
      e.password = _pass.text;
      e.url = _url.text.trim();
      e.note = _note.text.trim();
      e.group = _group;
      if (widget.entry == null) {
        await widget.vault.add(e);
      } else {
        await widget.vault.update(e);
      }
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        snack(context, 'Gagal menyimpan');
      }
    }
  }

  Future<void> _generator() async {
    final r = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _GeneratorSheet(),
    );
    if (r != null) {
      setState(() {
        _pass.text = r;
        _hide = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isNew = widget.entry == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isNew ? 'Tambah password' : 'Ubah password'),
        actions: [
          TextButton(onPressed: _saving ? null : _save, child: const Text('Simpan')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _title,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) {
              if (_titleError != null) setState(() => _titleError = null);
            },
            decoration: InputDecoration(
              labelText: 'Nama (mis. Gmail, Instagram)',
              errorText: _titleError,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _group,
            decoration: const InputDecoration(labelText: 'Kelompok', border: OutlineInputBorder()),
            items: [
              for (final g in kPasswordGroups)
                DropdownMenuItem(
                  value: g,
                  child: Row(children: [Icon(groupIcon(g), size: 20), const SizedBox(width: 10), Text(g)]),
                ),
            ],
            onChanged: (v) => setState(() => _group = v ?? 'Lainnya'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _user,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Username / email',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pass,
            obscureText: _hide,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'Password',
              border: const OutlineInputBorder(),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: _hide ? 'Tampilkan' : 'Sembunyikan',
                    icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                  IconButton(
                    tooltip: 'Buat password acak',
                    icon: const Icon(Icons.auto_awesome),
                    onPressed: _generator,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Alamat website (opsional)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            minLines: 2,
            maxLines: 5,
            decoration: const InputDecoration(labelText: 'Catatan (opsional)', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _saving ? null : _save, child: const Text('Simpan')),
        ],
      ),
    );
  }
}

class _GeneratorSheet extends StatefulWidget {
  const _GeneratorSheet();

  @override
  State<_GeneratorSheet> createState() => _GeneratorSheetState();
}

class _GeneratorSheetState extends State<_GeneratorSheet> {
  double _len = 16;
  bool _upper = true;
  bool _digits = true;
  bool _symbols = true;
  late String _value = _make();

  String _make() => generatePassword(
        length: _len.round(),
        upper: _upper,
        digits: _digits,
        symbols: _symbols,
      );

  void _regen() => setState(() => _value = _make());

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(14),
            ),
            child: SelectableText(
              _value,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontFamily: 'monospace', letterSpacing: 1),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text('Panjang ${_len.round()}'),
              Expanded(
                child: Slider(
                  value: _len,
                  min: 8,
                  max: 32,
                  divisions: 24,
                  onChanged: (v) {
                    _len = v;
                    _regen();
                  },
                ),
              ),
            ],
          ),
          Wrap(
            spacing: 8,
            children: [
              FilterChip(
                label: const Text('A-Z'),
                selected: _upper,
                onSelected: (v) {
                  _upper = v;
                  _regen();
                },
              ),
              FilterChip(
                label: const Text('Angka'),
                selected: _digits,
                onSelected: (v) {
                  _digits = v;
                  _regen();
                },
              ),
              FilterChip(
                label: const Text('Simbol'),
                selected: _symbols,
                onSelected: (v) {
                  _symbols = v;
                  _regen();
                },
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _regen,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Buat ulang'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  onPressed: () => Navigator.pop(context, _value),
                  child: const Text('Pakai'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
