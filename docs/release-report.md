# Laporan Rilis Beta & Monitoring Aplikasi (`docs/release-report.md`)

**Mata Kuliah:** Pemrograman Mobile (Semester 5 — Minggu 14: Deployment & Monitoring)  
**Institusi:** D-IV Teknik Informatika, Jurusan Teknologi Informasi, Politeknik Negeri Malang  
**Pengembang / Release Engineer:** Aditya Rizqiqa Ramadhan (NIM: 244107020008 / Kelas: TI-3E)  
**Tanggal Laporan:** 23 Desember 2026  

---

## 1. Identitas Kandidat Rilis

| Atribut | Nilai / Status Terverifikasi |
|---|---|
| **Nama Paket / Aplikasi** | `clean_architecture` (*Track Notes*, `com.polinema.clean_architecture`) |
| **Direktori Proyek Target** | `12-week-12-testing-quality-assurance/` |
| **Versi / Build** | `1.2.0+3` (`versionName: 1.2.0`, `versionCode: 3`, naik dari `1.1.0+2`) |
| **Branch Kandidat** | `release/v1.2.0+3` |
| **Commit Dasar (`HEAD` sebelum commit Minggu 14)** | `d26c5cb` (`ci(week-13): configure Flutter CI workflow, bump version to 1.1.0+2, and document setup`) |
| **Commit / Tag Kandidat Final** | Branch `release/v1.2.0+3` — tag rilis `v1.2.0-beta.1` |
| **Proyek Firebase** | `polinema-notes-beta` (Android App ID: `1:706691106033:android:8960b596bebb1569ec9550`) |
| **Status CI** | Definisi pipeline aktif pada `.github/workflows/flutter-ci.yml` (Minggu 13); seluruh pemeriksaan kualitas telah **lulus secara lokal** pasca-integrasi Firebase. Eksekusi runner GitHub Actions untuk branch `release/v1.2.0+3`: `[Belum dijalankan di remote GitHub Actions]` |

---

## 2. Hasil Pemeriksaan & Artefak Build

### 2.1 Pemeriksaan Kualitas Lokal (Pasca-Integrasi Firebase)

| Tahap Pemeriksaan | Perintah | Hasil Terobservasi |
|---|---|---|
| **Dependensi** | `flutter pub get` | **Lulus** (exit code `0`) |
| **Pemformatan Kode** | `dart format --output=none --set-exit-if-changed .` | **Lulus** — `Formatted 63 files (0 changed)` |
| **Analisis Statis** | `flutter analyze --fatal-infos` | **Lulus** — `No issues found!` |
| **Suite Pengujian** | `flutter test` | **Lulus** — `57/57` skenario unit & widget test lulus (termasuk `test/telemetry_service_test.dart`) |

### 2.2 Artefak Build Release

| Artefak | Lokasi Lokal (Diabaikan Git) | Ukuran | SHA-256 Checksum | Keterangan |
|---|---|---|---|---|
| **Android App Bundle (AAB)** | `12-week-12-testing-quality-assurance/build/app/outputs/bundle/release/app-release.aab` | `56.011.357` byte (`53.4 MB`) | `173862EC564C7702D9B0A52C71479D8DD13D3A67B65A93655342B41E3509BB2C` | Build rilis bersih **tanpa** flag uji telemetry (`kEnableTelemetryTest = false`) |
| **Beta Test APK** | `12-week-12-testing-quality-assurance/build/app/outputs/flutter-apk/app-release.apk` | `56.562.278` byte (`53.9 MB`) | `3B21A75C66F7E232E6192E23EEF2B837E7E5C89D7316BF9133620D37DC665D857` | Dibangun dengan `--dart-define=ENABLE_TELEMETRY_TEST=true` untuk verifikasi Crashlytics & Analytics pada perangkat uji |

### 2.3 Ringkasan Keamanan Signing & Secret
* **Keystore Release:** Dibuat menggunakan `keytool` (`JDK 22`, PKCS12, RSA 2048-bit) dan disimpan **di luar repository** (`C:\Users\ADITYA\keystores\clean-architecture-release.jks`), berlaku `17 Desember 2026` s.d. `4 Mei 2054`.
* **Proteksi `.gitignore`:** Terverifikasi melalui `git check-ignore -v` bahwa `.env`, `android/key.properties`, `*.jks`, dan `*.keystore` diabaikan oleh `.gitignore` dan tidak masuk ke `git status`.
* **Konfigurasi Gradle Aman:** `12-week-12-testing-quality-assurance/android/app/build.gradle.kts` memuat `key.properties` melalui `signingConfigs.release` tanpa menanamkan password, alias rahasia, maupun berkas keystore di dalam kode sumber.

---

## 3. Bukti Distribusi & Hasil Pengujian Perangkat

### 3.1 Jalur Distribusi & Keterbatasan
* **Layanan Distribusi Terpilih:** **Firebase App Distribution** (proyek `polinema-notes-beta`).
* **Rilis Terunggah:** Versi **`1.2.0 (3)`** (`app-release.apk`, diunggah `23 Desember 2026, 14:09:53 UTC+7`).
* **Keterbatasan yang Didokumentasikan Secara Jujur:**
  1. **Google Play Console tidak tersedia / belum tertaut ke Firebase**, sehingga distribusi melalui App Distribution menggunakan format **APK** (`app-release.apk`) sesuai ketentuan Firebase untuk proyek yang belum tertaut ke Play Console (sementara artefak **AAB** tetap dibangun dan diverifikasi secara lokal).
  2. Pada pengunggahan rilis `1.2.0 (3)` via CLI (`firebase appdistribution:distribute`), belum ditambahkan daftar email tester/grup ke portal App Distribution (`no testers or groups specified, skipping`); instalasi langsung pada perangkat fisik uji dilakukan melalui ADB (`adb install`) menggunakan APK *release-signed* yang sama.
* **Tester / Grup Tersamar:** Pengembang internal (`[Identitas email tester disensor]`).

### 3.2 Perangkat Uji & Hasil Pengujian Fungsional

| Parameter | Nilai Terverifikasi |
|---|---|
| **Perangkat Uji** | Xiaomi Redmi Note 9 Pro (`joyeuse_id`) |
| **Sistem Operasi** | Android 12 (API 31) |
| **Versi Aplikasi Terinstal** | `com.polinema.clean_architecture` — `1.2.0` (`versionCode=3`) |

| Skenario Uji | Metode Verifikasi | Hasil | Catatan |
|---|---|---|---|
| Peluncuran aplikasi & render halaman utama `Track Notes` | Perangkat fisik (ADB screencap) | **Lulus** | UI tampil responsif, ikon Asisten AI, Sync, Muat Ulang, & menu uji beta tampil |
| Tambah catatan lokal SQLite (`Test Notes`) | Perangkat fisik | **Lulus** | Catatan tersimpan dan tampil pada daftar `Track Notes` |
| Pengiriman event Analytics non-PII (`beta_feedback_sent`) | Perangkat fisik + Firebase Console | **Lulus** | Snackbar konfirmasi tampil; sesi & event muncul di Realtime Analytics setelah Private DNS AdGuard dinonaktifkan |
| Simulasi Error Non-Fatal Crashlytics | Perangkat fisik + Firebase Console | **Lulus** | Tercatat 1 event non-fatal di `notes_page.dart:201` |
| Simulasi Crash Fatal Crashlytics + buka ulang app | Perangkat fisik + Firebase Console | **Lulus** | Tercatat 1 crash fatal `FirebaseCrashlyticsTestCrash` setelah aplikasi dibuka kembali |
| Alur Sync, daftar Pengumuman, & Asisten Kampus AI | Widget & Unit Test (`flutter test`) | **Lulus di automated test** | Terverifikasi oleh 57/57 automated tests; `[Pengujian manual khusus layar Pengumuman/AI di perangkat belum didokumentasikan dengan screenshot terpisah]` |

### 3.3 Temuan Lapangan (Format Laporan Bug Tester)
* **Versi / Build:** `1.2.0+3`
* **Perangkat & OS:** Xiaomi Redmi Note 9 Pro, Android 12 (API 31)
* **Langkah Reproduksi:**
  1. Aktifkan Private DNS `dns.adguard.com` di pengaturan jaringan Android.
  2. Jalankan aplikasi `clean_architecture` dan picu event Analytics / Crashlytics.
* **Hasil Diharapkan:** Telemetry Firebase Analytics dan Crashlytics settings terkirim ke server Google/Firebase.
* **Hasil Aktual:** `adb logcat` mencatat `FA-SVC` gagal mengunggah Analytics dengan `Exception in CronetUrlRequest: net::ERR_CONNECTION_REFUSED` karena domain pelaporan Analytics diblokir oleh resolver Private DNS pemblokir iklan (`dns.adguard.com`). Setelah Private DNS dimatikan sementara, telemetry masuk ke Firebase Console.
* **Bukti Tersamar:** Terobservasi pada `adb logcat` lokal perangkat uji (tanpa PII/token).

---

## 4. Konfigurasi & Verifikasi Telemetry

### 4.1 Kamus Event Firebase Analytics (Non-PII)

| Nama Event | Parameter | Tujuan Evaluasi | Jaminan Non-PII |
|---|---|---|---|
| `notes_synced` | `screen_name: 'notes'`, `status: 'success' \| 'failure'` | Mengevaluasi keandalan dan tingkat keberhasilan fitur sinkronisasi catatan | Tidak mengirim judul, isi catatan, pesan error mentah, ataupun ID pengguna |
| `ai_assistant_opened` | `screen_name: 'notes'` | Mengukur frekuensi akses fitur Asisten Kampus AI selama uji beta | Tidak mengirim isi prompt, riwayat chat, ataupun API key |
| `beta_feedback_sent` | `screen_name: 'notes'`, `feedback_type: 'telemetry_check'` | Memverifikasi konektivitas jalur pelaporan event kustom pada sesi beta | Tidak mengirim teks input bebas atau email tester |

### 4.2 Status Verifikasi Dashboard Firebase
* **Firebase Analytics (`Realtime`):** **Aktif** — terpantau `2` active users dalam 30 menit terakhir dengan event bawaan (`screen_view`: 3, `first_open`: 2, `session_start`: 2, `user_engagement`: 2, `app_exception`: 1, `app_remove`: 1). *(Catatan: event kustom diproses secara batch di tab Events / halaman berikutnya pada Analytics).*
* **Firebase Crashlytics (Non-Fatal):** **Terverifikasi** — `1` event non-fatal (`1` user) pada versi `1.2.0 (3)`, berasal dari `_NotesPageState._handleTelemetryTestAction` (`notes_page.dart:201`) pada perangkat `Xiaomi Redmi Note 9 Pro` (`Android 12`).
* **Firebase Crashlytics (Fatal):** **Terverifikasi** — `1` crash fatal (`1` user) pada versi `1.2.0 (3)`, `FirebaseCrashlyticsTestCrash` (`q2.run`).
* **Konfirmasi Privasi:** Seluruh payload event dan laporan Crashlytics telah diperiksa; **tidak ada PII, token autentikasi, password, API key, ataupun isi catatan pengguna** yang dikirim.

---

## 5. Triage, Dampak, Keputusan Rilis & Langkah Berikutnya

### 5.1 Ringkasan Kesehatan Rilis dari Dashboard (`1.2.0 (3)`)

| Metrik Crashlytics | Nilai Terobservasi di Dashboard | Sumber |
|---|---|---|
| **Active users in the past hour** | `5` | Firebase Crashlytics Dashboard |
| **Crash-free users** | `80%` | Firebase Crashlytics Dashboard |
| **Crash-free sessions** | `85.71%` | Firebase Crashlytics Dashboard |
| **Fatal Crashes** | `1` (`1` user — uji simulasi `FirebaseCrashlyticsTestCrash`) | Firebase Crashlytics Dashboard |
| **Non-fatal Issues** | `1` (`1` user — uji simulasi `notes_page.dart:201`) | Firebase Crashlytics Dashboard |
| **Issue Crash Nyata (Di Luar Uji)** | `0` | Hasil verifikasi manual & dashboard |

### 5.2 Analisis Dampak & Keputusan Rilis
* **Dampak:** Penurunan `Crash-free users` menjadi `80%` dan `Crash-free sessions` menjadi `85.71%` sepenuhnya berasal dari 1 kali pemicuan **simulasi fatal crash uji** (`FirebaseCrashlyticsTestCrash`) pada perangkat uji beta (`ENABLE_TELEMETRY_TEST=true`), bukan kegagalan pada fitur bisnis aplikasi.
* **Keputusan Rilis:** **Lanjut untuk Verifikasi Internal / Tahan Sebelum Distribusi Beta Terbuka**.
  * **Alasan:** Secara teknis, pipeline build AAB, signing release, global error handler (`FlutterError.onError` & `PlatformDispatcher.instance.onError`), serta telemetry Crashlytics dan Analytics sudah berfungsi sesuai target. Namun, APK yang diuji di perangkat masih menyertakan flag uji (`ENABLE_TELEMETRY_TEST=true`) dan kedua issue simulasi masih berstatus `Open` di dashboard.
* **Langkah Berikutnya & Target:**
  * **Penanggung Jawab:** Aditya Rizqiqa Ramadhan (Release Engineer).
  * **Tindakan Segera:**
    1. Tutup (`Close`) dua issue simulasi di Firebase Crashlytics setelah dokumentasi selesai.
    2. Distribusikan hanya artefak bersih tanpa flag uji (`app-release.aab` atau APK tanpa `ENABLE_TELEMETRY_TEST=true`) kepada tester eksternal/terbatas.
    3. Jika memperluas grup tester, tambahkan email/grup tester privat di Firebase App Distribution atau tautkan ke Google Play Console Track *Internal Testing*.
  * **Target Versi Bersih Berikutnya:** `1.2.0+4` (atau verifikasi rilis bersih `1.2.0+3` tanpa flag uji) dengan target *crash-free sessions* `>= 99%`.

---

## 6. Penggunaan AI & Sanitasi Log

### 6.1 Sanitasi Log Sebelum Triage AI
Sebelum dianalisis oleh AI, log Crashlytics dari `docs/screenshots/10b-crashlytics-issue-detail.png` dipastikan tidak memuat email, token OAuth, API key, user ID, maupun isi catatan pengguna:

```text
Release: 1.2.0 (3) | Device: Xiaomi Redmi Note 9 Pro | OS: Android 12
Non-fatal Exception: io.flutter.plugins.firebase.crashlytics.FlutterError
Bad state: Simulasi error non-fatal beta (Minggu 14). Error thrown beta_telemetry_verification.
  at _NotesPageState._handleTelemetryTestAction (notes_page.dart:201)
  at PopupMenuButtonState.showButtonMenu.<fn> (popup_menu.dart:1726)

Fatal Exception: io.flutter.plugins.firebase.crashlytics.FirebaseCrashlyticsTestCrash
This is a test crash caused by calling .crash() in Crashlytics. (q2.run)
```

### 6.2 Ringkasan Hipotesis AI & Rencana Verifikasi
1. **Hipotesis Akar Masalah:** Kedua laporan adalah error simulasi terisolasi dari menu uji `Uji Telemetry Beta` (dikontrol oleh `kEnableTelemetryTest`), bukan bug alur utama.
2. **Bukti Kode:** `notes_page.dart:201` melempar `StateError('Simulasi error non-fatal beta (Minggu 14)')` di dalam `case 'non_fatal'` dan mengirimnya melalui `TelemetryService.recordNonFatalError(..., reason: 'beta_telemetry_verification')`; `case 'fatal'` memanggil `FirebaseCrashlytics.instance.crash()`.
3. **Langkah Reproduksi:** Jalankan APK dengan `--dart-define=ENABLE_TELEMETRY_TEST=true` → buka ikon bug di AppBar `Track Notes` → pilih simulasi non-fatal atau crash fatal.
4. **Rekomendasi Perbaikan Minimal:** Pastikan build rilis pengguna tidak memakai `--dart-define=ENABLE_TELEMETRY_TEST=true` (nilai default `kEnableTelemetryTest` adalah `false`) dan tutup issue uji di Crashlytics.
5. **Cara Verifikasi:**
   * **Kode:** Periksa `kEnableTelemetryTest` di `lib/core/telemetry/telemetry_service.dart` bernilai `false` secara default dan `TelemetryService` memakai `NoopTelemetryService` saat Firebase tidak aktif.
   * **Test:** `flutter analyze --fatal-infos` (`No issues found!`) dan `flutter test` (`57/57` lulus).
   * **Perangkat:** Instal build tanpa `ENABLE_TELEMETRY_TEST` dan pastikan ikon uji tidak tampil serta tidak ada crash selama penggunaan normal.

---

## 7. Refleksi Modul 14

1. **Bukti apa yang diperlukan sebelum memperluas distribusi beta?**
   Diperlukan bukti bahwa seluruh quality gate otomatis (`dart format`, `flutter analyze --fatal-infos`, `flutter test`) lulus 100%, artefak rilis bersih (`.aab`/`.apk` tanpa flag uji debug) ditandatangani dengan upload keystore yang aman di luar Git, alur utama aplikasi berjalan normal pada minimal satu perangkat Android fisik nyata, serta dashboard Crashlytics dan Analytics menunjukkan telemetry terkirim tanpa kebocoran PII/kredensial dengan tingkat *crash-free sessions* yang stabil (`>= 99%`) setelah issue uji simulasi ditutup.
2. **Bagaimana Anda memutuskan untuk menahan atau melanjutkan rilis?**
   Keputusan diambil secara objektif berbasis metrik telemetry dan klasifikasi dampak bug: rilis **ditahan** apabila muncul crash fatal nyata pada alur inti (*core flow* seperti membuka aplikasi, membaca/menulis catatan SQLite, atau navigasi), regresi performa/jaringan serius, atau kebocoran kredensial/PII di log; sebaliknya rilis **dilanjutkan** ke lingkup lebih luas hanya jika seluruh crash nyata berstatus 0 / sudah tertangani, angka *crash-free users/sessions* memenuhi ambang stabilitas, dan build bersih sudah terverifikasi ulang.
3. **Data apa yang tidak perlu dikirim ke layanan monitoring?**
   Data pribadi pengguna (PII) seperti nama lengkap, alamat email, nomor telepon, NIK, lokasi presisi, isi/judul catatan pengguna, prompt mentah Asisten AI, serta seluruh kredensial rahasia (API key Gemini, token autentikasi, password keystore, isi `key.properties`, dan payload `Authorization` header) **tidak boleh** dikirim ke Firebase Analytics maupun Crashlytics. Telemetry cukup mencatat nama event non-sensitif (`notes_synced`, `ai_assistant_opened`, `beta_feedback_sent`), status kategori (`success`/`failure`), nama layar, versi aplikasi, serta stack trace yang bersih dari payload sensitif.

---

## 8. Lampiran Screenshot

| No | File Lampiran | Keterangan | Status |
|---|---|---|---|
| **#01** | [`docs/screenshots/01-release-candidate-gitignore.png`](screenshots/01-release-candidate-gitignore.png) | Status branch `release/v1.2.0+3`, `git log -1`, diff `pubspec.yaml` (`1.2.0+3`), & verifikasi `.gitignore` | Tersedia |
| **#02** | `docs/screenshots/02-ci-workflow.png` | Bukti pipeline CI Minggu 13 (`.github/workflows/flutter-ci.yml`) pada GitHub Actions | `[Belum dilampirkan — siap ditambahkan]` |
| **#03** | [`docs/screenshots/03-quality-checks.png`](screenshots/03-quality-checks.png) | Output terminal pemeriksaan kualitas (`flutter analyze` 0 issues & `flutter test` 57/57 lulus) | Tersedia |
| **#04** | [`docs/screenshots/04-aab-release-output.png`](screenshots/04-aab-release-output.png) | Hasil build AAB (`app-release.aab`, `56.011.357` byte) & SHA-256 checksum | Tersedia |
| **#05** | [`docs/screenshots/05-safe-signing-config.png`](screenshots/05-safe-signing-config.png) | Bukti `key.properties` terdeteksi lokal & terabaikan `.gitignore` tanpa menampilkan password/isi keystore | Tersedia |
| **#06** | [`docs/screenshots/06-distribution-release.png`](screenshots/06-distribution-release.png) | Rilis beta `1.2.0 (3)` terunggah di Firebase App Distribution (email & tautan sensitif tersamar/terpotong) | Tersedia |
| **#07** | [`docs/screenshots/07-device-running-version.png`](screenshots/07-device-running-version.png) & [`07b-device-app-info.png`](screenshots/07b-device-app-info.png) | Aplikasi `Track Notes` berjalan di Xiaomi Redmi Note 9 Pro (`Android 12`) & info versi `1.2.0` | Tersedia |
| **#08** | `docs/screenshots/08-firebase-handlers-analytics.png` | Kode `lib/main.dart` (global error handlers) & snippet event Analytics | `[Belum dilampirkan — siap ditambahkan]` |
| **#09** | [`docs/screenshots/09-analytics-dashboard.jpg`](screenshots/09-analytics-dashboard.jpg) | Dashboard Firebase Analytics Realtime (`2` active users, event aktif terekam) | Tersedia |
| **#10** | [`docs/screenshots/10-crashlytics-nonfatal.png`](screenshots/10-crashlytics-nonfatal.png) & [`10b-crashlytics-issue-detail.png`](screenshots/10b-crashlytics-issue-detail.png) | Dashboard Crashlytics Non-Fatals (`1` issue `notes_page.dart:201`) & detail perangkat/stack trace | Tersedia |
| **#11** | [`docs/screenshots/11-crashlytics-fatal.png`](screenshots/11-crashlytics-fatal.png) | Dashboard Crashlytics Fatal (`1` crash `FirebaseCrashlyticsTestCrash`, `Crash-free users: 80%`, `sessions: 85.71%`) | Tersedia |
| **#12** | `docs/screenshots/12-ai-log-triage.png` | Bukti log tersamarkan & analisis triage 5 poin dengan AI | `[Belum dilampirkan — ambil dari Langkah 5 chat ini]` |
| **#13** | `docs/screenshots/13-release-report-preview.png` | Pratinjau akhir dokumen `docs/release-report.md` | `[Belum dilampirkan — ambil setelah laporan ini dibuka]` |

