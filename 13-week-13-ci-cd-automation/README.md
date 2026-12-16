# Minggu 13 — CI/CD & Otomatisasi dengan GitHub Actions

Folder `13-week-13-ci-cd-automation/` mendokumentasikan penerapan **Continuous Integration (CI)**, **Quality Gate Otomatis**, **Semantic Versioning**, dan **Release Build Android** menggunakan **GitHub Actions** untuk project Flutter terpilih di repository monorepo ini.

---

## 1. Pemilihan Project Target & Struktur Repository

Dari hasil pemindaian seluruh folder project Flutter pada repository (`01-week-1` hingga `12-week-12`), project yang dipilih sebagai target pipeline CI/CD adalah **`12-week-12-testing-quality-assurance/`** (`name: clean_architecture`) karena:

- Memiliki cakupan pengujian terlengkap: **15 file unit/widget test** (+ fake repository/service terisolasi dan `integration_test/`).
- Konfigurasi `pubspec.yaml` menggunakan `sdk: ^3.13.2` yang bersih dan kompatibel dengan Flutter `stable` (`3.47.2` / Dart `3.13.2`).
- Konfigurasi Android pada `12-week-12-testing-quality-assurance/android/app/build.gradle.kts` telah siap dibuild menjadi **APK** dan **AAB** release (`versionCode = flutter.versionCode`, `versionName = flutter.versionName`, `JavaVersion.VERSION_17`).
- **Lokasi Subfolder:** Project berada di dalam subfolder `12-week-12-testing-quality-assurance/` (bukan di root Git), sehingga workflow ditempatkan di root repository (`.github/workflows/flutter-ci.yml`) dengan `defaults.run.working-directory: 12-week-12-testing-quality-assurance` serta prefix subfolder pada path artefak.
- **Branch Utama Git:** `main`.

---

## 2. Daftar Perubahan & Audit Keamanan

| Berkas | Perubahan yang Dilakukan | Keterangan |
| :--- | :--- | :--- |
| [`.github/workflows/flutter-ci.yml`](../.github/workflows/flutter-ci.yml) | **Dibuat baru** | Pipeline GitHub Actions `Flutter CI` (`test-and-build`) pada runner `ubuntu-latest` |
| [`12-week-12-testing-quality-assurance/pubspec.yaml`](../12-week-12-testing-quality-assurance/pubspec.yaml) | **Dimodifikasi** | Kenaikan versi Semantic Versioning dari `1.0.0+1` menjadi `1.1.0+2` |
| [`12-week-12-testing-quality-assurance/.gitignore`](../12-week-12-testing-quality-assurance/.gitignore) | **Dimodifikasi** | Penambahan aturan pengabaian secret & keystore (`.env`, `.env.*`, `key.properties`, `*.jks`, `*.keystore`, `*.p12`, `*.pem`) |

### Hasil Audit Keamanan & Secret
- **Git Tracking:** Tidak ada file keystore (`.jks`, `.keystore`), sertifikat (`.p12`, `.pem`), `.env`, maupun `key.properties` yang ikut ter-track oleh Git (`android/.gitignore` dan `.gitignore` project telah mengabaikannya).
- **Kode Sumber & `--dart-define`:** Tidak ditemukan penyimpanan token privat, password, API key produksi, maupun penggunaan `--dart-define` / `fromEnvironment` untuk data rahasia di `lib/` ataupun `test/` (hanya placeholder UI `'AIza...'` dan string dummy pada unit/widget test).

---

## 3. Spesifikasi Workflow `.github/workflows/flutter-ci.yml`

- **Nama Workflow:** `Flutter CI`
- **Trigger (`on:`):** `push` ke `main`, `pull_request` ke `main`, dan `workflow_dispatch`
- **Permissions:** `contents: read` (prinsip *least privilege*)
- **Concurrency:** `group: ${{ github.workflow }}-${{ github.ref }}` dengan `cancel-in-progress: true`
- **Job `test-and-build` (`runs-on: ubuntu-latest`):**
  - `defaults.run.working-directory: 12-week-12-testing-quality-assurance`
  1. `actions/checkout@v4`
  2. `subosito/flutter-action@v2` (`channel: stable`, `cache: true`)
  3. `flutter pub get`
  4. `dart format --output=none --set-exit-if-changed .`
  5. `flutter analyze --fatal-infos`
  6. `flutter test --coverage`
  7. `flutter build apk --release`
  8. `flutter build appbundle --release`
  9. `actions/upload-artifact@v4` (`name: android-builds`, `if-no-files-found: error`, `retention-days: 7`) mengunggah:
     - `12-week-12-testing-quality-assurance/build/app/outputs/flutter-apk/app-release.apk`
     - `12-week-12-testing-quality-assurance/build/app/outputs/bundle/release/app-release.aab`

---

## 4. Hasil Verifikasi Quality Gate Lokal (Pasca-Perubahan)

Seluruh tahapan Quality Gate dijalankan berurutan di direktori `12-week-12-testing-quality-assurance/` setelah pembaruan `pubspec.yaml` (`1.1.0+2`) dan `.gitignore`:

| Tahap | Perintah | Hasil |
| :--- | :--- | :--- |
| 1. Dependensi | `flutter pub get` | Lulus (exit code `0`) |
| 2. Formatting | `dart format --output=none --set-exit-if-changed .` | Lulus — `Formatted 60 files (0 changed)` |
| 3. Static Analysis | `flutter analyze --fatal-infos` | Lulus — `No issues found!` |
| 4. Automated Tests & Coverage | `flutter test --coverage` | Lulus — `55` test lulus seluruhnya; `coverage/lcov.info` terbentuk (`17.852` byte) |
| 5. Release APK | `flutter build apk --release` | Lulus — `build/app/outputs/flutter-apk/app-release.apk` (`52.9MB`) |
| 6. Release App Bundle | `flutter build appbundle --release` | Lulus — `build/app/outputs/bundle/release/app-release.aab` (`51.4MB`) |

---

## 5. Risiko Keamanan & Kesiapan Produksi

Sebelum artefak dirilis ke pengguna akhir / Google Play Store, beberapa hal berikut masih perlu ditangani:

1. **Konfigurasi Release Signing:** `12-week-12-testing-quality-assurance/android/app/build.gradle.kts` saat ini masih menggunakan `signingConfigs.getByName("debug")` pada `buildTypes.release`. Rilis produksi wajib memakai upload keystore khusus yang disimpan di luar Git (misalnya melalui GitHub Actions Secrets yang di-encode Base64).
2. **Isolasi Workflow Rilis dari PR Fork:** Workflow `pull_request` tetap dibatasi tanpa akses secret signing (`permissions: contents: read`), sedangkan proses signing dan rilis produksi dipisahkan ke job/workflow khusus berbasis tag (`v*`) dengan proteksi *deployment environment*.
3. **Tinjauan Izin Manifest & Pengujian Perangkat Fisik:** Pada `12-week-12-testing-quality-assurance/android/app/src/main/AndroidManifest.xml`, izin `android.permission.INTERNET` belum dideklarasikan (saat ini baru tersedia di `src/debug/AndroidManifest.xml`), sehingga fitur jaringan (`dio`, `cached_network_image`, dan Gemini AI chat) perlu penambahan izin `INTERNET` di manifest utama serta verifikasi langsung di perangkat Android fisik menggunakan APK release.

---

## 6. Alur Eksekusi Git & Tagging Rilis

```powershell
# 1. Buat branch fitur untuk menguji workflow pada Pull Request ke main
git checkout -b ci/week-13-flutter-actions

# 2. Stage berkas terkait Minggu 13 dan commit
git add .github/workflows/flutter-ci.yml 12-week-12-testing-quality-assurance/pubspec.yaml 12-week-12-testing-quality-assurance/.gitignore 13-week-13-ci-cd-automation/README.md
git commit -m "ci(week-13): add Flutter CI workflow, bump version to 1.1.0+2, and document setup"

# 3. Push branch dan buat Pull Request ke main di GitHub
git push -u origin ci/week-13-flutter-actions
```

Setelah Pull Request di-merge ke `main` dan run CI pada `main` berstatus hijau:

```powershell
git checkout main
git pull origin main
git tag -a v1.1.0 -m "Release v1.1.0 (build 2) with automated Flutter CI pipeline"
git push origin v1.1.0
```

