# Threat Model — Clean Architecture App (Minggu 15)

Ruang lingkup: aplikasi target `12-week-12-testing-quality-assurance/` (`clean_architecture` v`1.2.0+3`, arsitektur Feature-First Clean Architecture + Riverpod 3.x).

## Inventaris Aset & Ancaman

| ID | Aset | Klasifikasi | Ancaman / Jalur Serangan | OWASP 2024 | Kontrol Existing & Hardening | Risiko Awal | Risiko Sisa |
| --- | --- | --- | --- | --- | --- | --- | --- |
| AST-01 | Gemini API Key (input pengguna) | Terbatas | Kebocoran via `SharedPreferences`, backup Android, keyboard cache, dialog pre-fill, error message, atau log | M1, M6, M9 | `ApiKeySecureStorage` (`flutter_secure_storage` v11.2.0, RSA-OAEP + AES-GCM, `migrateWithBackup: false`), `allowBackup="false"`, `AiSettingsDialog` tanpa pre-fill & tanpa IME learning, `logDebugRedacted` | Tinggi | Rendah |
| AST-02 | Keystore rilis & `android/key.properties` | Terbatas | Ter-commit ke Git atau bocor lewat log CI | M1, M8 | `key.properties`, `*.jks`, `*.keystore` di `.gitignore` (terverifikasi tidak ada di riwayat Git); secret scan di `flutter-ci.yml` | Tinggi | Rendah |
| AST-03 | Prompt & catatan pengguna (`notes`, `clean_notes.db`) | Konfidensial | PII/kredensial terkirim ke Gemini API atau terekstrak dari backup perangkat | M6, M9 | `SanitizePrompt` menyensor NIK, HP, email, `AIza...`, dan `Bearer ...`; `android:allowBackup="false"` | Tinggi | Sedang |
| AST-04 | Komunikasi jaringan API (`generativelanguage.googleapis.com`) | Konfidensial | MitM / downgrade ke HTTP cleartext / trust CA tidak sah | M5 | Endpoint HTTPS, `usesCleartextTraffic="false"`, `network_security_config.xml` (trust system CA), helper `buildPinnedDio` untuk domain terkendali | Sedang | Rendah |
| AST-05 | Artefak rilis APK/AAB | Internal | Reverse engineering simbol Dart & analisis statis mudah dilakukan | M7 | `--obfuscate --split-debug-info=build/symbols` di `flutter-ci.yml` | Sedang | Rendah |
| AST-06 | Rantai pasok dependensi (`pubspec.yaml`/`pubspec.lock`) | Internal | Paket tidak terpakai atau usang menambah permukaan serangan | M2 | `shared_preferences` tidak terpakai dihapus; audit `flutter pub outdated --no-transitive` ditambahkan di CI | Sedang | Sedang |
| AST-07 | Konfigurasi klien Firebase (`firebase_options.dart`, `google-services.json`) | Internal | Penyalahgunaan API key klien jika tidak dibatasi package/SHA-1 | M1, M8 | Hanya identifier klien (bukan admin key); perlu pembatasan aplikasi di Google Cloud Console (dicatat di `risk-register.md`) | Sedang | Rendah |

## Catatan Siklus Hidup Kredensial
Aplikasi saat ini tidak memiliki login/JWT backend sendiri; kredensial sensitif yang dikelola di klien adalah **Gemini API Key** milik pengguna:
1. Input via `AiSettingsDialog` (obscured, tanpa suggestions/autocorrect/IME learning).
2. Disimpan terenkripsi melalui `ApiKeyStore` (`ApiKeySecureStorage` → Android KeyStore / iOS Keychain).
3. Dibaca hanya saat request ke endpoint HTTPS Gemini melalui header `x-goog-api-key` (bukan query string URL).
4. Saat user menekan **Hapus** atau mengganti kunci, nilai lama dihapus/ditimpa di secure storage dan UI tidak pernah menampilkan ulang nilai tersimpan.

## Keputusan Privasi & Data Minimization (UU No. 27/2022 PDP)
- **Publik**: pengumuman kampus (`announcements_cache.db`).
- **Internal**: konfigurasi tema, kuota harian (`ai_quota`).
- **Konfidensial**: catatan pengguna (`clean_notes.db`), prompt chat sebelum sanitasi.
- **Terbatas**: Gemini API Key (secure storage, tidak dikirim ke Analytics/Crashlytics).
- Telemetry Firebase (`TelemetryService`) hanya mengirim nama event dan metadata non-PII (`screen_name`, `status`, `feedback_type`).

