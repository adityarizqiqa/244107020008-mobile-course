# Minggu 14 — Deployment & Monitoring

Folder `14-week-14-deployment-monitoring/` mendokumentasikan praktik rilis beta terbatas, penandatanganan *Android App Bundle* (AAB), integrasi **Firebase Crashlytics** & **Firebase Analytics** non-PII, distribusi rilis **Firebase App Distribution**, serta triage log berbasis AI untuk aplikasi target **`12-week-12-testing-quality-assurance/`** (`clean_architecture` v`1.2.0+3`).

## Dokumen Laporan Utama
* Laporan rilis lengkap tersedia di [`docs/release-report.md`](../docs/release-report.md).
* Lampiran screenshot terorganisir (`01`–`13`) tersedia di [`docs/screenshots/`](../docs/screenshots/) (dan arsip tangkapan layar asli selama pengujian berada di [`screenshots/`](screenshots/)).

## Ringkasan Implementasi Teknis
1. **Release Signing Aman (`android/app/build.gradle.kts`):** Memakai `signingConfigs.release` berbasis `android/key.properties` yang diabaikan `.gitignore` dengan upload keystore tersimpan di luar repositori.
2. **Quality Gate & Build Artefak:** `flutter pub get`, `dart format --output=none --set-exit-if-changed .` (`63` file), `flutter analyze --fatal-infos` (`No issues found!`), `flutter test` (`57/57` lulus), serta `flutter build appbundle --release` (`app-release.aab`, `53.4 MB`).
3. **Firebase Crashlytics & Analytics:** Terhubung ke proyek `polinema-notes-beta` via `flutterfire configure`, pemasangan `FlutterError.onError` & `PlatformDispatcher.instance.onError` di `lib/main.dart`, izin `INTERNET` pada `AndroidManifest.xml`, layanan `TelemetryService` (`notes_synced`, `ai_assistant_opened`, `beta_feedback_sent`), dan menu uji telemetry terisolasi di balik `--dart-define=ENABLE_TELEMETRY_TEST=true`.
4. **Verifikasi Perangkat & Distribusi:** Teruji di perangkat fisik **Xiaomi Redmi Note 9 Pro (Android 12)** dan terunggah sebagai rilis `1.2.0 (3)` di **Firebase App Distribution** (format APK karena akun Play Console belum tertaut).

