import 'package:flutter/material.dart';

class Profile {
  Profile({required this.id, required this.name});

  final String id;
  String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};

  factory Profile.fromJson(Map<String, dynamic> j) =>
      Profile(id: j['id'] as String, name: j['name'] as String);
}

class DocCategory {
  const DocCategory(this.name, this.icon, this.color, {this.custom = false, this.iconKey = 'folder'});
  final String name;
  final IconData icon;
  final Color color;

  /// True untuk kategori buatan pengguna (bisa diubah dan dihapus).
  final bool custom;
  final String iconKey;

  Map<String, dynamic> toJson() => {'name': name, 'icon': iconKey, 'color': color.toARGB32()};

  factory DocCategory.fromJson(Map<String, dynamic> j) {
    final key = (j['icon'] as String?) ?? 'folder';
    return DocCategory(
      j['name'] as String,
      kIconChoices[key] ?? Icons.folder_outlined,
      Color((j['color'] as num?)?.toInt() ?? 0xFF64748B),
      custom: true,
      iconKey: kIconChoices.containsKey(key) ? key : 'folder',
    );
  }
}

/// Pilihan ikon untuk kategori buatan sendiri.
const Map<String, IconData> kIconChoices = {
  'folder': Icons.folder_outlined,
  'star': Icons.star_outline,
  'family': Icons.family_restroom,
  'child': Icons.child_care,
  'pet': Icons.pets,
  'insurance': Icons.shield_outlined,
  'tax': Icons.receipt_long_outlined,
  'card': Icons.credit_card,
  'travel': Icons.flight_outlined,
  'phone': Icons.smartphone,
  'law': Icons.gavel,
  'charity': Icons.volunteer_activism_outlined,
  'business': Icons.business_center_outlined,
  'book': Icons.menu_book_outlined,
  'medical': Icons.medical_services_outlined,
  'house': Icons.house_outlined,
  'bike': Icons.two_wheeler,
  'shop': Icons.shopping_bag_outlined,
  'lock': Icons.lock_outline,
  'heart': Icons.favorite_border,
};

/// Pilihan warna untuk kategori buatan sendiri.
const List<Color> kColorChoices = [
  Color(0xFF2563EB),
  Color(0xFF0891B2),
  Color(0xFF059669),
  Color(0xFF65A30D),
  Color(0xFFCA8A04),
  Color(0xFFEA580C),
  Color(0xFFDC2626),
  Color(0xFFDB2777),
  Color(0xFF7C3AED),
  Color(0xFF475569),
];

/// Kategori buatan pengguna (diisi oleh Store).
List<DocCategory> customCategories = [];

/// Semua kategori: bawaan, buatan sendiri, lalu "Lainnya" di paling akhir.
List<DocCategory> allCategories() {
  final last = kCategories.last;
  return [
    ...kCategories.where((c) => c.name != last.name),
    ...customCategories,
    last,
  ];
}

const List<DocCategory> kCategories = [
  DocCategory('Identitas', Icons.badge_outlined, Color(0xFF2563EB)),
  DocCategory('Kendaraan', Icons.directions_car_outlined, Color(0xFFEA580C)),
  DocCategory('Pendidikan', Icons.school_outlined, Color(0xFF7C3AED)),
  DocCategory('Properti', Icons.home_work_outlined, Color(0xFF059669)),
  DocCategory('Keuangan', Icons.account_balance_outlined, Color(0xFFCA8A04)),
  DocCategory('Kesehatan', Icons.health_and_safety_outlined, Color(0xFFDC2626)),
  DocCategory('Pekerjaan', Icons.work_outline, Color(0xFF0891B2)),
  DocCategory('Lainnya', Icons.folder_outlined, Color(0xFF64748B)),
];

IconData categoryIcon(String name) {
  for (final c in allCategories()) {
    if (c.name == name) return c.icon;
  }
  return Icons.folder_outlined;
}

Color categoryColor(String name) {
  for (final c in allCategories()) {
    if (c.name == name) return c.color;
  }
  return const Color(0xFF64748B);
}

class Doc {
  Doc({
    required this.id,
    required this.profileId,
    required this.title,
    required this.category,
    required this.tags,
    required this.note,
    required this.type,
    required this.pages,
    required this.createdAt,
    required this.updatedAt,
    this.expiry,
  });

  final String id;
  final String profileId;
  String title;
  String category;
  List<String> tags;
  String note;

  /// 'image' atau 'pdf'
  final String type;

  /// Path relatif terhadap folder penyimpanan aplikasi.
  final List<String> pages;
  DateTime? expiry;
  final DateTime createdAt;
  DateTime updatedAt;

  /// Cadangan Google Drive: path halaman -> ID file di Drive.
  Map<String, String> driveIds = {};

  /// ID folder Drive tempat berkas ini disimpan.
  String? driveParent;

  /// Kapan terakhir berhasil diunggah.
  DateTime? syncedAt;

  /// Teks hasil baca otomatis dari foto (null = belum dibaca).
  String? ocr;

  /// True jika salinan di HP dihapus (hanya ada di Drive + gambar kecil).
  bool offloaded = false;

  bool get isPdf => type == 'pdf';

  /// True jika belum diunggah atau ada perubahan setelah unggahan terakhir.
  bool get needsSync {
    final s = syncedAt;
    return s == null || updatedAt.isAfter(s) || pages.any((e) => !driveIds.containsKey(e));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'title': title,
        'category': category,
        'tags': tags,
        'note': note,
        'type': type,
        'pages': pages,
        'expiry': expiry?.toIso8601String(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'driveIds': driveIds,
        'driveParent': driveParent,
        'syncedAt': syncedAt?.toIso8601String(),
        'offloaded': offloaded,
        'ocr': ocr,
      };

  factory Doc.fromJson(Map<String, dynamic> j) => Doc(
        id: j['id'] as String,
        profileId: j['profileId'] as String,
        title: j['title'] as String,
        category: (j['category'] as String?) ?? 'Lainnya',
        tags: ((j['tags'] as List?) ?? const []).map((e) => e.toString()).toList(),
        note: (j['note'] as String?) ?? '',
        type: (j['type'] as String?) ?? 'image',
        pages: ((j['pages'] as List?) ?? const []).map((e) => e.toString()).toList(),
        expiry: j['expiry'] == null ? null : DateTime.tryParse(j['expiry'] as String),
        createdAt: DateTime.tryParse((j['createdAt'] as String?) ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse((j['updatedAt'] as String?) ?? '') ?? DateTime.now(),
      )
        ..driveIds = ((j['driveIds'] as Map?) ?? const {})
            .map((k, v) => MapEntry(k.toString(), v.toString()))
        ..driveParent = j['driveParent'] as String?
        ..syncedAt = j['syncedAt'] == null ? null : DateTime.tryParse(j['syncedAt'] as String)
        ..offloaded = (j['offloaded'] as bool?) ?? false
        ..ocr = j['ocr'] as String?;
}
