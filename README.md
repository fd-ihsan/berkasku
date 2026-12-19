# Berkasku

Aplikasi Android untuk menyimpan berkas penting (KTP, KK, SIM, ijazah, STNK, surat tanah, dll) dan, nanti, password. Sinkron ke Google Drive milik pengguna sendiri.

## Status

Tahap 1: PIN (sidik jari opsional), multi-profil, tambah berkas (kamera / galeri / PDF), kompres foto, kategori, label, masa berlaku, preview dengan zoom, pencarian.

Berikutnya: password manager, sinkron Google Drive, bagikan (JPG/PDF), cek update otomatis.

## Unduh

Ambil APK terbaru di halaman [Releases](../../releases).

Pasang pertama kali: izinkan "Pasang dari sumber tidak dikenal" untuk browser/file manager. Update berikutnya cukup pasang APK baru di atas yang lama, tanpa hapus aplikasi.

## Build

APK dibuat otomatis oleh GitHub Actions (`.github/workflows/build.yml`) setiap ada perubahan di branch `main`. Folder `android/` dibuat otomatis lewat `flutter create` lalu disesuaikan oleh `tools/patch_android.py`.

### Kunci tanda tangan (wajib untuk rilis resmi)

Tambahkan 4 secret di Settings > Secrets and variables > Actions:

| Nama | Isi |
| --- | --- |
| `KEYSTORE_BASE64` | isi file keystore (.jks) dalam base64 |
| `KEYSTORE_PASSWORD` | password keystore |
| `KEY_ALIAS` | alias kunci |
| `KEY_PASSWORD` | password kunci |

Tanpa secret ini, build hanya menerbitkan "APK uji" (pre-release) yang tidak bisa di-update ke versi resmi.

**Simpan cadangan keystore.** Kalau hilang, pengguna harus menghapus aplikasi dulu setiap update.
