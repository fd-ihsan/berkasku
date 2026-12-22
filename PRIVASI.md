# Kebijakan Privasi Berkasku

Berkasku adalah aplikasi penyimpan berkas dan password pribadi.

**Data yang disimpan.** Foto, PDF, catatan, dan password yang Anda masukkan disimpan di HP Anda. Pengembang tidak memiliki server dan tidak menerima data Anda.

**Google Drive.** Aplikasi meminta Anda masuk dengan akun Google, dan berkas dikirim langsung dari HP ke Google Drive Anda sendiri. Aplikasi memakai izin `drive.file`, sehingga hanya bisa melihat file yang dibuatnya sendiri. Berkas tidak dienkripsi di Drive agar bisa dicari. Password dicadangkan dalam bentuk terenkripsi dengan kata sandi cadangan buatan Anda.

**Yang tidak dilakukan.** Tidak ada iklan, pelacakan, analitik, atau penjualan data. Data tidak dibagikan ke pihak lain.

**Keamanan.** PIN aplikasi disimpan dalam bentuk hash. Password dienkripsi AES-256 di HP. Anda bertanggung jawab menjaga PIN dan kata sandi cadangan.

**Menghapus data.** Hapus berkas dari aplikasi, atau hapus folder Berkasku di Google Drive Anda. Memutus Google Drive di Pengaturan menghentikan sinkronisasi.

**Kontak.** Buat issue di https://github.com/fd-ihsan/berkasku/issues
