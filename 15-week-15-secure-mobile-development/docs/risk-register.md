# Risk Register — Minggu 15

Aplikasi target: `12-week-12-testing-quality-assurance/` (`clean_architecture` v`1.2.0+3`).

## Risiko Sisa & Keputusan Penerimaan

| ID | Risiko Sisa | Kategori | Likelihood | Impact | Level | Keputusan | Justifikasi & Tindak Lanjut |
| --- | --- | --- | --- | --- | --- | --- | --- |
| RSK-01 | `clean_notes.db` dan `ai_assistant_cache.db` tidak terenkripsi di perangkat root | M9 | Rendah | Sedang | Sedang | Diterima sementara | Aplikasi menyimpan catatan kuliah/draft non-kredensial; `allowBackup="false"` sudah aktif dan PII disensor sebelum masuk chat AI. Migrasi ke SQLCipher dipertimbangkan jika fitur menyimpan data konfidensial tinggi. |
| RSK-02 | API key klien Firebase (`firebase_options.dart`, `google-services.json`) ter-track di Git | M1, M8 | Rendah | Sedang | Rendah | Diterima dengan kontrol | Identifier klien FlutterFire memang disematkan ke binary aplikasi. Mitigasi wajib: batasi API key berdasarkan Android package name (`com.polinema.clean_architecture`) dan SHA-1 di Google Cloud Console. |
| RSK-03 | `build.gradle.kts` fallback ke `debug` signing jika `key.properties` tidak tersedia | M8 | Rendah | Tinggi | Sedang | Diterima untuk CI/dev | Memungkinkan build CI tanpa menyimpan keystore di repo publik. Untuk distribusi produksi, pipeline rilis wajib menyuntikkan keystore via CI/CD secrets dan menolak build debug-signed. |
| RSK-04 | Gemini API dipanggil langsung dari klien (BYOK — pengguna memasukkan key sendiri) | M1, M3 | Sedang | Sedang | Sedang | Diterima untuk lingkup tugas | Tidak ada backend proxy produksi. Kunci tidak pernah di-hardcode di repo dan disimpan di `flutter_secure_storage`. Untuk produksi nyata, pindahkan panggilan LLM ke backend perantara dengan autentikasi & rate limit server. |
| RSK-05 | `FLAG_SECURE` belum diaktifkan global di `MainActivity.kt` | M6 | Rendah | Rendah | Rendah | Diterima | Layar utama tidak menampilkan token/password dan API key tidak lagi di-pre-fill di `AiSettingsDialog` (default `obscureText: true`). Mengaktifkan `FLAG_SECURE` global juga menghalangi dokumentasi screenshot tugas; opsi `WindowManager.LayoutParams.FLAG_SECURE` dapat dipasang pada versi produksi bila layar sensitif bertambah. |
| RSK-06 | Beberapa dependensi direct tertinggal versi minor/patch/mayor | M2 | Rendah | Sedang | Rendah | Dimonitor | `flutter pub outdated --no-transitive` dijalankan di CI sebagai laporan audit. Upgrade mayor (`cached_network_image`, `cupertino_icons`) dijadwalkan terpisah agar tidak memicu regresi tanpa pengujian penuh. |
| RSK-07 | Tidak ada certificate pinning pada endpoint `generativelanguage.googleapis.com` | M5 | Rendah | Sedang | Rendah | Diterima | Domain pihak ketiga milik Google; pinning tanpa kendali rotasi CA berisiko menyebabkan outage total. TLS sistem tetap wajib (`usesCleartextTraffic="false"`, `network_security_config.xml`). |

## Skenario Mini Project (Aplikasi Catatan & Asisten Kampus)
- **Tiga aset paling kritis**: (1) API Key/kredensial akses layanan AI, (2) catatan & prompt pengguna yang berpotensi memuat PII, (3) keystore rilis APK/AAB.
- **Dua kontrol wajib diterapkan**: penyimpanan kredensial di `flutter_secure_storage` dengan redaksi error/log (`SEC-002`, `SEC-004`) dan penonaktifan backup/cleartext di Android (`SEC-001`).
- **Dua risiko diterima secara sadar**: database catatan lokal tanpa SQLCipher (`RSK-01`) dan panggilan langsung BYOK ke Gemini tanpa backend proxy (`RSK-04`).
- **Rencana verifikasi satu sprint**:
  1. Otomatisasi CI: secret scan, `flutter pub outdated`, `flutter analyze --fatal-infos`, `flutter test`, dan release obfuscated build.
  2. Uji manual perangkat uji: verifikasi `shared_prefs` tidak memuat API key dan verifikasi gagalnya HTTP cleartext.
  3. Review berkala pembatasan API key Firebase di Google Cloud Console.
- **Trade-off**: menolak enkripsi database penuh & backend proxy menjaga jadwal sprint dan kesederhanaan arsitektur tugas kuliah, sambil tetap menutup risiko tertinggi (kebocoran API key, cleartext traffic, backup eksposur, dan bocornya detail exception).

