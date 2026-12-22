import 'package:flutter/material.dart';

import '../models.dart';
import '../storage.dart';
import 'common.dart';
import 'motion.dart';

/// Penjelasan status penyimpanan berkas.
String syncStatusText(Doc d) {
  if (d.needsSync) return 'Hanya di HP, belum tersinkron';
  if (d.offloaded) return 'Hanya di Google Drive (salinan di HP dihapus)';
  final t = d.syncedAt;
  return t == null
      ? 'Tersinkron ke Google Drive'
      : 'Tersinkron ke Google Drive (${fmtDateTime(t)})';
}

/// Ikon status: hanya di HP / tersinkron ke Drive / hanya di Drive.
class SyncBadge extends StatelessWidget {
  const SyncBadge({super.key, required this.doc, this.size = 22, this.onImage = false});

  final Doc doc;
  final double size;
  final bool onImage;

  @override
  Widget build(BuildContext context) {
    late final IconData icon;
    late final Color color;
    if (doc.needsSync) {
      icon = Icons.smartphone;
      color = Colors.orange.shade800;
    } else if (doc.offloaded) {
      icon = Icons.cloud_outlined;
      color = Colors.blue.shade700;
    } else {
      icon = Icons.cloud_done;
      color = Colors.green.shade700;
    }
    final badge = Icon(icon, size: size * 0.82, color: color);
    return Tooltip(
      message: syncStatusText(doc),
      child: onImage
          ? Container(
              width: size + 6,
              height: size + 6,
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: badge,
            )
          : badge,
    );
  }
}

/// Label masa berlaku: merah jika lewat, oranye jika <= 60 hari.
class ExpiryChip extends StatelessWidget {
  const ExpiryChip({super.key, required this.doc, this.onDark = false});

  final Doc doc;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final e = doc.expiry;
    if (e == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final now = DateTime.now();
    final days = e.difference(now).inDays;
    late final String text;
    late final Color bg;
    late final Color fg;
    if (e.isBefore(now)) {
      text = 'Kedaluwarsa';
      bg = Colors.red.shade600;
      fg = Colors.white;
    } else if (days <= 60) {
      text = days == 0 ? 'Hari ini' : '$days hari lagi';
      bg = Colors.orange.shade700;
      fg = Colors.white;
    } else {
      text = fmtDate(e);
      bg = onDark ? Colors.white24 : scheme.surfaceContainerHighest;
      fg = onDark ? Colors.white : scheme.onSurfaceVariant;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: TextStyle(fontSize: 11.5, color: fg, fontWeight: FontWeight.w600)),
    );
  }
}

/// Kartu besar bergaya dompet untuk berkas penting (KTP, SIM, STNK, dst).
class DocCard extends StatelessWidget {
  const DocCard({
    super.key,
    required this.doc,
    required this.store,
    required this.onTap,
    this.width = 270,
  });

  final Doc doc;
  final Store store;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final base = categoryColor(doc.category);
    final dark = HSLColor.fromColor(base).withLightness(0.22).toColor();
    return SizedBox(
      width: width,
      child: Pressable(
        child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [base, dark],
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (!doc.isPdf && doc.pages.isNotEmpty)
                    Opacity(
                      opacity: 0.32,
                      child: Image.file(
                        store.previewOf(doc),
                        key: ValueKey(doc.updatedAt.millisecondsSinceEpoch),
                        fit: BoxFit.cover,
                        cacheWidth: 540,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black.withAlpha(150)],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              doc.isPdf ? Icons.picture_as_pdf_outlined : categoryIcon(doc.category),
                              color: Colors.white,
                              size: 26,
                            ),
                            const Spacer(),
                            ExpiryChip(doc: doc, onDark: true),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          doc.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          doc.category,
                          style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Baris berkas untuk daftar.
class DocTile extends StatelessWidget {
  const DocTile({super.key, required this.doc, required this.store, required this.onTap});

  final Doc doc;
  final Store store;
  final VoidCallback onTap;

  Widget _leading() {
    final color = categoryColor(doc.category);
    Widget icon(IconData i) => Container(
          width: 54,
          height: 54,
          decoration: BoxDecoration(
            color: color.withAlpha(40),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(i, color: color),
        );
    if (doc.isPdf || doc.pages.isEmpty) return icon(Icons.picture_as_pdf_outlined);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.file(
        store.previewOf(doc),
        key: ValueKey(doc.updatedAt.millisecondsSinceEpoch),
        width: 54,
        height: 54,
        fit: BoxFit.cover,
        cacheWidth: 162,
        errorBuilder: (_, __, ___) => icon(categoryIcon(doc.category)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = categoryColor(doc.category);
    final sub = doc.isPdf ? 'PDF' : '${doc.pages.length} hal';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Pressable(
        child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                _leading(),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '${doc.category} • $sub',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (doc.expiry != null) ...[
                  const SizedBox(width: 8),
                  ExpiryChip(doc: doc),
                ],
                const SizedBox(width: 8),
                SyncBadge(doc: doc),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Kotak berkas untuk tampilan 2 per baris: gambar besar + judul.
class DocGridItem extends StatelessWidget {
  const DocGridItem({super.key, required this.doc, required this.store, required this.onTap});

  final Doc doc;
  final Store store;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = categoryColor(doc.category);
    final Widget fallback = Container(
      color: color.withAlpha(40),
      alignment: Alignment.center,
      child: Icon(
        doc.isPdf ? Icons.picture_as_pdf_outlined : categoryIcon(doc.category),
        color: color,
        size: 40,
      ),
    );
    return Pressable(
      child: Material(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (doc.isPdf || doc.pages.isEmpty)
                      fallback
                    else
                      Image.file(
                        store.previewOf(doc),
                        key: ValueKey(doc.updatedAt.millisecondsSinceEpoch),
                        fit: BoxFit.cover,
                        cacheWidth: 480,
                        errorBuilder: (_, __, ___) => fallback,
                      ),
                    Positioned(top: 6, left: 6, child: SyncBadge(doc: doc, onImage: true)),
                    if (doc.expiry != null)
                      Positioned(top: 6, right: 6, child: ExpiryChip(doc: doc)),
                    if (!doc.isPdf && doc.pages.length > 1)
                      Positioned(
                        bottom: 6,
                        left: 6,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.black54,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${doc.pages.length} hal',
                            style: const TextStyle(color: Colors.white, fontSize: 11),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            doc.category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
