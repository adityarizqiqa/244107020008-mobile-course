# Minggu 12 — Pengujian & Jaminan Kualitas (*Testing & Quality Assurance*)

Folder `12-week-12-testing-quality-assurance/` melanjutkan codebase dari `11-week-11-performance-optimization/` dengan fokus pada **Refactoring Testability**, **Fake Repository Terisolasi**, **Unit Test**, **Widget Test**, **Integration Test**, serta **Quality Gate & Coverage Analysis** menggunakan **Clean Architecture** + **Riverpod 3** + **GoRouter**.

---

## Ringkasan Refactoring Testability (Fase 1)

1. **Kontrak Repository dengan `abstract interface class`:**
   - `NoteRepository` (`lib/features/notes/domain/repositories/note_repository.dart`)
   - `AnnouncementRepository` (`lib/features/announcements/domain/repositories/announcement_repository.dart`)
   - `AiRepository` (`lib/features/ai_assistant/domain/repositories/ai_repository.dart`)
   Seluruh kontrak disuntikkan melalui provider Riverpod (`noteRepositoryProvider`, `announcementRepositoryProvider`, `aiRepositoryProvider`) dan konstruktor use case sehingga mudah diganti dengan fake saat pengujian.
2. **Isolasi Router & App Entry (`lib/routes.dart` & `lib/main.dart`):**
   - Menambahkan factory `createAppRouter({String initialLocation = AppRoutes.notes})` dengan `GlobalKey<NavigatorState>` baru per instance dan parameter opsional `routerConfig` pada `CleanArchitectureApp` agar navigasi antar test tidak saling membocorkan state.
3. **Pemisahan Validasi & Penanganan Error UI (`notes_page.dart` & `announcement_providers.dart`):**
   - `_NoteEditorDialog` menampilkan pesan validasi/error secara deterministik di dalam dialog (`Key('note_dialog_error_text')`), serta `_submitNote`, `_executeDelete`, dan `_handleSync` menangani `Failure` maupun `Exception` dengan aman.
   - `PaginatedAnnouncementsNotifier.loadInitial()` diperbaiki agar me-reset `_swrSubscription` pada `onError`/`onDone` dan menggunakan `cancelOnError: true`, sehingga tombol **Coba Lagi** (`Retry`) selalu berfungsi pasca kegagalan stream.
4. **Explicit `Key` pada Elemen UI Interaktif:**
   - `NotesPage`: `notes_search_field`, `notes_search_clear_button`, `notes_reset_search_button`, `add_note_fab`, `notes_sync_button`, `notes_refresh_button`, `notes_loading_indicator`, `notes_error_view`, `notes_error_text`, `notes_retry_button`, `notes_initial_empty_state`, `note_editor_dialog`, `note_title_field`, `note_body_field`, `note_dialog_error_text`, `note_cancel_button`, `note_submit_button`, `note_menu_<id>`, `note_edit_menu_item`, `note_delete_menu_item`, `confirm_delete_button`, `cancel_delete_button`.
   - `AnnouncementsPage` & `MainScaffold`: `announcements_loading_indicator`, `announcements_error_view`, `announcements_retry_button`, `announcements_empty_state`, `announcements_refresh_button`, `announcement_card_<id>`, `nav_notes_tab`, `nav_announcements_tab`.
   - `AiChatPage`: `ai_settings_button`, `toggle_offline_mode_button`, `ai_prompt_field`, `send_ai_button`, `ai_error_banner`, `retry_ai_button`, `offline_fallback_button`, `gemini_api_key_field`, `save_api_key_button`.

---

## Pengujian dan Jaminan Kualitas

### 1. Tabel Skenario Pengujian

| Jenis Tes | Nama Skenario | Kategori | Hasil |
|---|---|---|:---:|
| Unit Test | `GetNotes` meneruskan daftar catatan dari `FakeNoteRepository` | Normal | Lulus |
| Unit Test | `GetNotes` meneruskan `LocalFailure` tanpa melempar | Kegagalan | Lulus |
| Unit Test | `GetNotes` meneruskan `Exception` dari repository (tidak berubah menjadi `[]`) | Kegagalan | Lulus |
| Unit Test | `AddNote` menyimpan catatan valid dan men-trim spasi berlebih | Normal | Lulus |
| Unit Test | `AddNote` menolak string kosong `''` dengan `ValidationFailure` | Kasus Tepi | Lulus |
| Unit Test | `AddNote` menolak input hanya spasi `'   '` dengan `ValidationFailure` | Kasus Tepi | Lulus |
| Unit Test | `AddNote` meneruskan `Exception` saat penyimpanan gagal | Kegagalan | Lulus |
| Unit Test | `UpdateNote` memperbarui catatan yang ada; menolak ID non-positif & judul spasi | Normal / Kasus Tepi | Lulus |
| Unit Test | `DeleteNote` menolak ID `0` dengan `ValidationFailure` | Kasus Tepi | Lulus |
| Unit Test | `SyncNotes` membersihkan dirty flag catatan yang belum sinkron | Normal | Lulus |
| Unit Test | `SearchNotes` mencocokkan query case-insensitive dengan spasi berlebih | Normal | Lulus |
| Unit Test | `SearchNotes` mengembalikan `[]` bila tidak cocok & semua item bila query `''` / `'    '` | Kasus Tepi | Lulus |
| Unit Test | `GetAnnouncements` mengambil halaman & mendukung pagination (`page`, `limit`) | Normal | Lulus |
| Unit Test | `GetAnnouncements` halaman di luar batas mengembalikan list kosong | Kasus Tepi | Lulus |
| Unit Test | `GetAnnouncements` meneruskan `NetworkFailure` & `Exception` repository | Kegagalan | Lulus |
| Unit Test | `GetAnnouncementDetail` mengembalikan detail cocok, menolak ID `<= 0`, dan `NotFoundFailure` | Normal / Kasus Tepi / Kegagalan | Lulus |
| Unit Test | `SanitizePrompt` menyensor NIK, HP, email; aman untuk teks normal, `''`, dan `'   '` | Normal / Kasus Tepi | Lulus |
| Unit Test | `ManageApiKey` menolak kunci kosong `'   '` dan menyimpan kunci valid setelah trim | Kasus Tepi / Normal | Lulus |
| Unit Test | `SendChatMessage` sensor PII, cache hit saat kuota habis, mode offline, kuota habis, & `Exception` | Normal / Kasus Tepi / Kegagalan | Lulus |
| Unit Test | `Core Format & Routing` (`formatDate`, `formatRelativeDate`, `parseIdFromRoute`, `parseRouteParam`) | Normal / Kasus Tepi | Lulus |
| Unit Test | `DioFactory` (`Accept-Encoding: gzip` + `RetryInterceptor` 1s, 2s) & `AnnouncementRepositoryImpl` SWR | Normal / Kegagalan | Lulus |
| Unit Test | `GeminiRemoteDataSource` pemetaan HTTP 400 `API_KEY_INVALID` ke `UnauthorizedFailure` & SSE stream | Normal / Kegagalan | Lulus |
| Widget Test | `NotesPage` menampilkan initial/empty state saat catatan kosong | Normal | Lulus |
| Widget Test | `NotesPage` menampilkan loading indicator (`Completer`), error state saat `Exception`, dan pulih saat retry | Kegagalan | Lulus |
| Widget Test | `NotesPage` menolak input `'   '` di dialog dan menampilkan pesan validasi inline | Kasus Tepi | Lulus |
| Widget Test | `NotesPage` alur tambah, sinkronisasi dirty badge, edit, dan hapus catatan via UI | Normal | Lulus |
| Widget Test | `NotesPage` search empty state dan tombol `Reset Pencarian` memulihkan daftar | Kasus Tepi | Lulus |
| Widget Test | `AnnouncementsPage` menampilkan empty state saat data kosong | Normal | Lulus |
| Widget Test | `AnnouncementsPage` menampilkan loading indicator, error state saat `Exception`, dan pulih saat retry | Kegagalan | Lulus |
| Widget Test | `AnnouncementsPage` infinite scroll memuat halaman ke-2 saat scroll mendekati akhir | Normal | Lulus |
| Widget Test | `AiChatPage` simpan API Key via dialog, kirim prompt, badge cache, & error banner offline fallback | Normal / Kegagalan | Lulus |
| Widget Test | `CleanArchitectureApp` smoke test memuat navigasi tab `Catatan` & `Pengumuman` | Normal | Lulus |
| Integration Test | E2E `integration_test/app_test.dart`: buka app -> validasi input kosong -> tambah, cari, sinkronisasi catatan -> navigasi tab Pengumuman -> buka detail | Normal / Kasus Tepi | Terkendala Perangkat (lihat di bawah) |

---

### 2. Ringkasan Eksekusi & Analisis

- **Static Analysis (`flutter analyze`):**
  ```text
  Analyzing 12-week-12-testing-quality-assurance...
  No issues found! (ran in 6.2s)
  ```
- **Formatting (`dart format lib test integration_test`):**
  Seluruh 60 berkas terformat sesuai standar resmi Dart (`0` issues).
- **Unit & Widget Tests (`flutter test --coverage`):**
  ```text
  00:26 +55: All tests passed!
  ```
  Seluruh **55 skenario** (unit test dan widget test) lulus tanpa penggunaan `Future.delayed`.
- **Coverage (`coverage/lcov.info`):**
  - Berkas `coverage/lcov.info` terbentuk.
  - **Total cakupan:** `1137 / 1690` baris tereksekusi (**67.28%**).
  - **100% coverage** pada seluruh Use Case inti Notes & Announcements (`add_note.dart`, `update_note.dart`, `delete_note.dart`, `get_notes.dart`, `search_notes.dart`, `sync_notes.dart`, `get_announcements.dart`, `get_announcement_detail.dart`), `sanitize_prompt.dart`, `core/format.dart`, dan `retry_interceptor.dart`.
  - **Cakupan tinggi pada Presentation & Logic:** `quota_badge.dart` (95.0%), `ai_chat_page.dart` (94.2%), `notes_page.dart` (93.4%), `send_chat_message.dart` (91.7%), `notes_providers.dart` (90.0%), `announcements_page.dart` (80.5%).
  - **Area belum tercover:** layer datasource/plugin platform (`note_db.dart`, `note_repository_impl.dart`, `ai_local_cache_datasource.dart`, `api_key_secure_storage.dart`, `ai_repository_impl.dart`) yang diisolasi oleh *Fake Repository* pada unit/widget test, serta `announcement_detail_page.dart` yang diuji melalui alur E2E `integration_test/app_test.dart`.
- **Integration Test & Kendala Perangkat:**
  - Pemeriksaan perangkat dengan `flutter devices` mendeteksi:
    ```text
    Found 1 connected device:
      Edge (web) • edge • web-javascript • Microsoft Edge 159.0.4402.55
    ```
  - Pemeriksaan emulator dengan `flutter emulators` menghasilkan:
    ```text
    Unable to find any emulator sources. Please ensure you have some Android AVD images available.
    ```
  - Eksekusi perintah:
    ```powershell
    flutter test integration_test/app_test.dart -d edge
    ```
    menghasilkan pesan kendala resmi Flutter CLI:
    ```text
    Web devices are not supported for integration tests yet.
    ```
  - Perintah eksekusi penuh pada perangkat mobile/desktop yang terhubung (misalnya Android emulator/device):
    ```powershell
    flutter test integration_test/app_test.dart -d <device_id>
    ```
- **Temuan Belum Terselesaikan:**
  - Belum tersedia Android AVD/perangkat fisik atau dukungan Developer Mode symlink Windows di mesin pengujian saat ini sehingga `integration_test/app_test.dart` belum dapat dijalankan langsung pada target Android/Windows, meskipun analisis statis dan pemformatan berkasnya sudah bersih (`No issues found!`).

---

### 3. Refleksi Praktikum

1. **Bug apa yang paling mungkin terlewat tanpa pengujian yang ditulis?**
   - Bug nyata pada `PaginatedAnnouncementsNotifier.loadInitial()` (`lib/features/announcements/presentation/providers/announcement_providers.dart`): sebelumnya `_swrSubscription` tidak di-reset ke `null` saat `onError`/`onDone` dan tidak memakai `cancelOnError: true`, sehingga `await _swrSubscription?.cancel()` menghalangi proses pemulihan saat pengguna menekan tombol **Coba Lagi** setelah stream melempar `Exception`. Bug ini langsung tertangkap oleh widget test `Loading & Error State` di `test/announcements_widget_test.dart`.
   - Selain itu, pada `_NoteEditorDialog` (`lib/features/notes/presentation/pages/notes_page.dart`), umpan balik validasi input kosong/spasi sebelumnya hanya dikirim ke `SnackBar` di belakang dialog dan exception mentah dari repository di `_submitNote`/`_executeDelete`/`_handleSync` tidak ditangkap dengan aman.
2. **Bagian mana yang membutuhkan fake repository, dan bagaimana fake tersebut membuat pengujian lebih konsisten?**
   - Kontrak `NoteRepository` (yang di produksi bergantung pada `sqflite` SQLite), `AnnouncementRepository` (yang bergantung pada `Dio` HTTP + cache SQLite), dan `AiRepository` (yang bergantung pada Gemini REST SSE + `FlutterSecureStorage` + `SharedPreferences`/file cache) wajib diganti dengan `FakeNoteRepository`, `FakeAnnouncementRepository`, dan `FakeAiRepository` di `test/fakes/`.
   - Dengan menyuntikkan fake yang memiliki parameter `error` (`Exception`), `failure` (`Failure`), serta `Completer<void>? fetchBlocker`, pengujian dapat menyimulasikan kondisi *loading*, *sukses*, *kosong*, dan *error jaringan/database* secara deterministik tanpa koneksi internet, tanpa native plugin channel, dan tanpa `Future.delayed`.
3. **Apa perbedaan nilai yang diberikan pengujian widget dan pengujian integrasi pada fitur yang diuji?**
   - **Widget test** memberikan verifikasi cepat dan terfokus per halaman/komponen (`NotesPage`, `AnnouncementsPage`, `AiChatPage`) terhadap *state* lokal UI seperti tampilan awal kosong, pesan validasi form, spinner loading, pesan error, dan pemulihan retry dengan kontrol penuh pada satu provider/repository.
   - **Integration test** (`integration_test/app_test.dart`) memverifikasi kohesi aplikasi secara utuh (*end-to-end*) mulai dari `CleanArchitectureApp`, konfigurasi `GoRouter` + `ShellRoute` + `MainScaffold` bottom navigation, keterkaitan state Riverpod lintas fitur (menambah, mencari, dan menyinkronkan catatan lalu berpindah tab ke daftar pengumuman dan membuka halaman detailnya).

---

## Cara Menjalankan Pengujian

```powershell
cd "12-week-12-testing-quality-assurance"
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze
flutter test
flutter test --coverage
flutter devices
# Jika perangkat Android/desktop tersedia:
flutter test integration_test/app_test.dart -d <device_id>
```
