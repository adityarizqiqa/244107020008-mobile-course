# Minggu 15 — Secure Mobile Development

Folder ini mendokumentasikan audit keamanan, hardening kode/konfigurasi, dan pengelolaan risiko untuk aplikasi target **`12-week-12-testing-quality-assurance/`** (`clean_architecture` v`1.2.0+3`, Feature-First Clean Architecture + Riverpod 3.x).

## Deliverable
- [`docs/threat-model.md`](docs/threat-model.md) — inventaris 7 aset, klasifikasi data (UU No. 27/2022 PDP), ancaman OWASP Mobile Top 10 (2024), dan siklus hidup kredensial.
- [`docs/security-review.md`](docs/security-review.md) — temuan `SEC-001` sampai `SEC-009` beserta bukti sebelum/sesudah, AI Verification Checklist, dan catatan certificate pinning.
- [`docs/risk-register.md`](docs/risk-register.md) — risiko sisa (`RSK-01`–`RSK-07`), justifikasi penerimaan, dan skenario mini project aplikasi kampus.
- [`screenshots/`](screenshots/) — bukti tangkapan layar yang sudah terverifikasi (`00`–`07`):
  - `00-live-track-notes.png` — tampilan utama aplikasi di Redmi Note 9 Pro (Android 12)
  - `01-git-hygiene.png` — bukti `key.properties` terabaikan `.gitignore` dan tidak ada di riwayat Git
  - `02-flutter-analyze-test.png` — hasil `flutter analyze --fatal-infos` dan `flutter test` (`65/65` lulus)
  - `03-dependency-audit.png` — hasil `flutter pub outdated --no-transitive`
  - `04-ai-settings-hardened.png` — `AiSettingsDialog` tanpa pre-fill API key tersimpan
  - `05-prompt-pii-redaction.png` — sensor PII & `AIza...` menjadi `[DATA_DISENSOR]` (mode offline)
  - `06-run-as-shared-prefs.png` — verifikasi `adb shell run-as` bahwa `FlutterSecureStorage.xml` hanya menyimpan ciphertext AES-GCM dan kosong setelah dihapus
  - `07-ci-security-obfuscate.png` — GitHub Actions `Flutter CI` #4 hijau (`6m 56s`), mencakup dependency check, secret scan, analyze, test coverage, dan build APK/AAB release ter-obfuscate

## Ringkasan Hardening
1. **Android & Jaringan:** `allowBackup="false"`, `usesCleartextTraffic="false"`, dan `network_security_config.xml` (trust system CA only) di `AndroidManifest.xml`, serta helper `buildPinnedDio` & `buildPinningPolicyInterceptor` di `lib/core/network/pinned_dio_io.dart` (domain pihak ketiga Gemini tidak di-pin).
2. **Secure Storage & UI Kredensial:** abstraksi `ApiKeyStore` dan `AndroidOptions` eksplisit untuk `flutter_secure_storage` v`11.2.0` (`migrateWithBackup: false`, RSA-OAEP + AES-GCM) di `api_key_secure_storage.dart`; `AiSettingsDialog` tidak lagi melakukan pre-fill key tersimpan dan menonaktifkan suggestions/autocorrect/IME learning.
3. **Redaksi Log, Error & Prompt:** `lib/core/security/security_logger.dart` (`redactSensitiveText`, `logDebugRedacted` hanya saat `kDebugMode`), pembersihan pesan error mentah di `ai_repository_impl.dart`, `gemini_remote_datasource.dart`, dan `notes_page.dart`, serta sensor `AIza...` dan `Bearer ...` di `sanitize_prompt.dart`.
4. **Rantai Pasok & CI:** penghapusan dependensi `shared_preferences` yang tidak terpakai dari `pubspec.yaml`, penambahan obfuscation (`--obfuscate --split-debug-info=build/symbols`), `flutter pub outdated --no-transitive`, dan secret scan pada `.github/workflows/flutter-ci.yml`.
5. **Uji Keamanan:** penambahan `test/security_controls_test.dart` (8 skenario unit & negatif).

## Hasil Verifikasi
- `flutter pub get`: sukses (7 paket unused dari `shared_preferences` dihapus dari `pubspec.lock`). Catatan: CLI di Windows menampilkan pengingat *Developer Mode* terkait symlink plugin setelah resolusi paket.
- `flutter analyze --fatal-infos`: `No issues found!` (`5.7s`).
- `flutter test`: `65/65` lulus (`All tests passed!`).

