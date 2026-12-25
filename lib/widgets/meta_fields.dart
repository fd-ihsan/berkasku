import 'package:flutter/material.dart';

import '../models.dart';
import '../storage.dart';
import 'category_editor.dart';
import 'common.dart';

/// Data isian (judul, kategori, label, masa berlaku, catatan).
class MetaDraft {
  MetaDraft({this.category});

  MetaDraft.from(Doc d) {
    title.text = d.title;
    tags.text = d.tags.join(', ');
    note.text = d.note;
    category = d.category;
    expiry = d.expiry;
  }

  final TextEditingController title = TextEditingController();
  final TextEditingController tags = TextEditingController();
  final TextEditingController note = TextEditingController();
  String? category;
  bool categoryError = false;
  DateTime? expiry;

  List<String> get tagList => tags.text
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  void dispose() {
    title.dispose();
    tags.dispose();
    note.dispose();
  }
}

class MetaFields extends StatefulWidget {
  const MetaFields({super.key, required this.draft, required this.store, this.onChanged});

  final MetaDraft draft;
  final Store store;
  final VoidCallback? onChanged;

  @override
  State<MetaFields> createState() => _MetaFieldsState();
}

class _MetaFieldsState extends State<MetaFields> {
  MetaDraft get d => widget.draft;

  void _changed() {
    setState(() {});
    widget.onChanged?.call();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: d.expiry ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Masa berlaku sampai',
    );
    if (picked != null) {
      d.expiry = picked;
      _changed();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: d.title,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Judul berkas',
            hintText: 'mis. KTP Budi',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => _changed(),
        ),
        const SizedBox(height: 14),
        InputDecorator(
          decoration: InputDecoration(
            labelText: 'Kategori',
            border: const OutlineInputBorder(),
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            errorText: (d.categoryError && d.category == null) ? 'Pilih kategori dulu' : null,
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: d.category,
              hint: const Text('Pilih kategori'),
              isExpanded: true,
              items: [
                for (final c in allCategories())
                  DropdownMenuItem(
                    value: c.name,
                    child: Row(children: [
                      Icon(c.icon, size: 20, color: c.color),
                      const SizedBox(width: 10),
                      Text(c.name),
                    ]),
                  ),
                const DropdownMenuItem(
                  value: '__new__',
                  child: Row(children: [
                    Icon(Icons.add_circle_outline, size: 20),
                    SizedBox(width: 10),
                    Text('Kategori baru...'),
                  ]),
                ),
              ],
              onChanged: (v) async {
                if (v == '__new__') {
                  final created = await showCategoryEditor(context, widget.store);
                  if (created != null && mounted) {
                    d.category = created;
                    d.categoryError = false;
                    _changed();
                  }
                  return;
                }
                if (v != null) {
                  d.category = v;
                  d.categoryError = false;
                  _changed();
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          controller: d.tags,
          decoration: const InputDecoration(
            labelText: 'Label (pisahkan dengan koma)',
            hintText: 'mis. asli, 2025, istri',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => _changed(),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.event_outlined),
                label: Text(
                  d.expiry == null
                      ? 'Masa berlaku (opsional)'
                      : 'Berlaku s/d ${fmtDate(d.expiry!)}',
                ),
              ),
            ),
            if (d.expiry != null)
              IconButton(
                tooltip: 'Hapus tanggal',
                icon: const Icon(Icons.close),
                onPressed: () {
                  d.expiry = null;
                  _changed();
                },
              ),
          ],
        ),
        const SizedBox(height: 14),
        TextField(
          controller: d.note,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            labelText: 'Catatan (opsional)',
            border: OutlineInputBorder(),
          ),
          onChanged: (_) => _changed(),
        ),
      ],
    );
  }
}
