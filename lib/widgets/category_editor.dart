import 'package:flutter/material.dart';

import '../models.dart';
import '../storage.dart';

/// Dialog buat atau ubah kategori buatan sendiri.
/// Mengembalikan nama kategori yang tersimpan, atau null jika dibatalkan.
Future<String?> showCategoryEditor(
  BuildContext context,
  Store store, {
  DocCategory? existing,
}) {
  final name = TextEditingController(text: existing?.name ?? '');
  var iconKey = existing?.iconKey ?? 'folder';
  var color = existing?.color ?? kColorChoices.first;
  String? err;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => AlertDialog(
        title: Text(existing == null ? 'Kategori baru' : 'Ubah kategori'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: name,
                maxLength: 24,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(labelText: 'Nama kategori', errorText: err),
              ),
              const SizedBox(height: 8),
              const Text('Ikon', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final e in kIconChoices.entries)
                    InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setS(() => iconKey = e.key),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: iconKey == e.key ? color.withAlpha(50) : null,
                          border: Border.all(
                            color: iconKey == e.key ? color : Colors.grey.shade400,
                            width: iconKey == e.key ? 2 : 1,
                          ),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(e.value, color: iconKey == e.key ? color : Colors.grey.shade700),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 14),
              const Text('Warna', style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in kColorChoices)
                    InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => setS(() => color = c),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                        child: color == c
                            ? const Icon(Icons.check, color: Colors.white, size: 20)
                            : null,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          FilledButton(
            onPressed: () async {
              final e = await store.saveCategory(
                oldName: existing?.name,
                name: name.text,
                iconKey: iconKey,
                color: color,
              );
              if (!ctx.mounted) return;
              if (e != null) {
                setS(() => err = e);
              } else {
                Navigator.pop(ctx, name.text.trim());
              }
            },
            child: const Text('Simpan'),
          ),
        ],
      ),
    ),
  );
}
