# Security Review & Hardening — Minggu 15

Aplikasi target: `12-week-12-testing-quality-assurance/` (`clean_architecture` v`1.2.0+3`).

## Ringkasan Pemeriksaan Awal
- Audit statis: `git check-ignore`, `git ls-files`, `git log --all` untuk file rahasia (`key.properties`, `*.jks`, `*.keystore`, `.env*`), pemindaian pola sensitif di `lib/`, review `AndroidManifest.xml`, `pubspec.yaml`, dan `.github/workflows/flutter-ci.yml`.
- Hasil higiene Git: `android/key.properties` terabaikan oleh `android/.gitignore:12` dan tidak pernah tercatat di riwayat Git. `firebase_options.dart` & `google-services.json` ter-track sebagai konfigurasi klien FlutterFire standar (nilai tidak dicantumkan dalam dokumen ini).
- Pemindaian dependensi: `flutter pub outdated --no-transitive` menemukan 4 dependensi direct minor/patch (`crypto`, `flutter_riverpod`, `go_router`, `sqflite`) dan 2 mayor tertahan (`cached_network_image`, `cupertino_icons`).

## Daftar Temuan & Perbaikan

| ID | Temuan | Bukti (Sebelum → Sesudah) | Dampak | Kemungkinan | Severity | Mitigasi | Status |
| --- | --- | --- | --- | --- | --- | --- | --- |
| SEC-001 | `AndroidManifest.xml` tidak menonaktifkan backup dan cleartext traffic serta belum memakai `networkSecurityConfig` | `android/app/src/main/AndroidManifest.xml` tanpa `allowBackup`/`usesCleartextTraffic`/`networkSecurityConfig` → ditambah ketiganya + `android/app/src/main/res/xml/network_security_config.xml` | Ekstraksi data via backup & risiko downgrade HTTP | Sedang | Tinggi | Nonaktifkan `allowBackup` dan `usesCleartextTraffic`, batasi CA ke system | Diperbaiki |
| SEC-002 | Error & exception mentah diteruskan ke pesan UI (`Failure`/`SnackBar`) dan tidak ada redaksi log | `gemini_remote_datasource.dart`, `ai_repository_impl.dart`, `notes_page.dart` menginterpolasi `$e` atau `raw.trim()` → pesan generik aman + `logDebugRedacted` (`kDebugMode`) di `lib/core/security/security_logger.dart` | Kebocoran detail internal, header, atau potongan API key | Sedang | Tinggi | Redaksi pola sensitif & matikan log di release build | Diperbaiki |
| SEC-003 | `AiSettingsDialog` mengisi ulang API key tersimpan ke `TextEditingController` tanpa menonaktifkan IME learning | `ai_settings_dialog.dart` (`_controller.text = existingKey`) → tidak pre-fill, tambah `enableSuggestions: false`, `autocorrect: false`, `enableIMEPersonalizedLearning: false` | Paparan rahasia di UI/memori/cache keyboard | Sedang | Tinggi | Hapus pre-fill, matikan caching keyboard | Diperbaiki |
| SEC-004 | `ApiKeySecureStorage` belum memiliki abstraksi interface yang dapat diuji dan `AndroidOptions` eksplisit | `api_key_secure_storage.dart` langsung memakai `const FlutterSecureStorage()` → tambah `abstract interface class ApiKeyStore` + `AndroidOptions(resetOnError: true, migrateWithBackup: false, keyCipherAlgorithm: RSA_ECB_OAEPwithSHA_256andMGF1Padding, storageCipherAlgorithm: AES_GCM_NoPadding)` | Sulit diuji terisolasi & bergantung pada perilaku default plugin | Rendah | Sedang | Abstraksi `ApiKeyStore` + opsi eksplisit v11.2.0 | Diperbaiki |
| SEC-005 | `SanitizePrompt` belum menyensor pola API key (`AIza...`) dan `Bearer` token | `sanitize_prompt.dart` hanya menyensor email, NIK, HP → ditambah regex `_googleApiKeyRegex` dan `_bearerRegex` | Kredensial yang tidak sengaja ditempel user ikut terkirim ke API AI | Sedang | Tinggi | Perluas sanitasi sebelum request & penyimpanan pesan chat | Diperbaiki |
| SEC-006 | Belum ada helper certificate pinning Dio untuk endpoint terkendali | `lib/core/network/` hanya punya `dio_factory.dart` → ditambah `lib/core/network/pinned_dio_io.dart` (`SecurityContext(withTrustedRoots: false)`, `badCertificateCallback => false`, blokir HTTP & host di luar allowlist) | Risiko MitM pada backend milik sendiri di masa depan | Rendah | Sedang | Sediakan helper teruji tanpa mem-pin domain pihak ketiga (Google Gemini) | Diperbaiki |
| SEC-007 | Pipeline CI membangun APK/AAB tanpa obfuscation, audit dependensi, dan secret scan | `.github/workflows/flutter-ci.yml` → tambah `--obfuscate --split-debug-info=build/symbols`, `flutter pub outdated --no-transitive`, dan `grep` hardcoded key | Artefak rilis mudah dibongkar & risiko secret ter-commit tidak terdeteksi | Sedang | Sedang | Hardening langkah CI release | Diperbaiki |
| SEC-008 | Dependensi `shared_preferences` tidak terpakai di `pubspec.yaml` | `pubspec.yaml` memuat `shared_preferences: ^2.5.6` dengan 0 import di `lib/`, `test/`, `integration_test/` → dihapus | Permukaan serangan rantai pasok berlebih | Rendah | Rendah | Minimisasi dependensi | Diperbaiki |
| SEC-009 | Database SQLite lokal (`clean_notes.db`, `ai_assistant_cache.db`) belum dienkripsi | `note_db.dart` & `ai_local_cache_datasource.dart` memakai `sqflite` biasa | Data terbaca pada perangkat yang di-root | Rendah | Sedang | Diterima sementara dengan mitigasi `allowBackup="false"` dan sanitasi prompt | Diterima |

## Catatan Certificate Pinning
Endpoint aktif aplikasi adalah `generativelanguage.googleapis.com` (domain pihak ketiga milik Google). Sesuai panduan modul, domain pihak ketiga yang tidak dikendalikan pengembang **tidak di-pin** agar rotasi sertifikat tidak memutus layanan. Helper `buildPinnedDio` disiapkan di `lib/core/network/pinned_dio_io.dart` untuk backend kampus/pribadi apabila ditambahkan kemudian, dengan prosedur rotasi: sertakan CA cadangan sebelum masa berlaku sertifikat berakhir dan uji kegagalan sertifikat di staging.

## AI Verification Checklist & Refactoring
Prompt yang digunakan (disamarkan, tanpa nilai kredensial/URL privat):
> Peran: reviewer keamanan aplikasi mobile. Konteks: Flutter, `flutter_secure_storage`, Dio, penyimpanan lokal. Petakan potensi masalah ke OWASP Mobile Top 10 (2024), beri alasan, dampak, dan langkah verifikasi. Tandai ketidakpastian.

| Pemeriksaan | Hasil Verifikasi Manual |
| --- | --- |
| API sesuai versi paket terpasang? | **Ditolak/dikoreksi**: contoh codelab `AndroidOptions(encryptedSharedPreferences: true)` sudah **tidak ada** pada `flutter_secure_storage` v`11.2.0` (`pubspec.lock`). Diganti ke opsi v11 yang valid (`RSA_ECB_OAEPwithSHA_256andMGF1Padding` + `AES_GCM_NoPadding`, `migrateWithBackup: false`). |
| False positive? | Nama variabel seperti `targetToken` di `lib/core/format.dart:56` dan `maxOutputTokens` di `gemini_remote_datasource.dart:101` bukan secret. |
| False negative yang ditemukan manual? | `AiSettingsDialog` pre-fill API key tersimpan, `shared_preferences` tidak terpakai, serta ketiadaan `enableIMEPersonalizedLearning: false`. |
| Bukti verifikasi refactoring | Ditambahkan unit & negative tests di `test/security_controls_test.dart` untuk `ApiKeyStore`, redaksi error repository/datasource, `SanitizePrompt`, `redactSensitiveText`, dan `buildPinnedDio`. |

## Demo `run-as` (Opsional pada Build Debug Sendiri)
Untuk membuktikan data di `shared_prefs` vs secure storage pada perangkat/emulator uji sendiri:
```powershell
adb shell run-as com.polinema.clean_architecture ls shared_prefs
adb shell run-as com.polinema.clean_architecture cat shared_prefs/FlutterSharedPreferences.xml
```
Catatan: perintah hanya sah dijalankan pada aplikasi debug milik sendiri; hapus data uji setelah pengambilan bukti.

