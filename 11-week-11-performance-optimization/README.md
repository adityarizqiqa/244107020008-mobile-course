# Minggu 11 — Optimasi Performa Aplikasi Flutter

Folder `11-week-11-performance-optimization/` merupakan kelanjutan dari project `10-week-10-ai-feature-integration/` yang dioptimasi pada aspek **CPU/Widget Rebuild**, **Lazy Loading & Gambar**, **Jaringan & Caching**, dan **Memory Hygiene** dengan tetap menjaga sterilitas **Clean Architecture** (`domain/` 100% Pure Dart).

---

## Ringkasan Optimasi yang Diterapkan

- **CPU & Build (`presentation/`):**
  - Isolasi state Riverpod menggunakan `ref.watch(provider.select(...))` dan sub-widget `Consumer` pada `AiChatPage`, `QuotaStatusBar`, `NotesPage`, dan `AnnouncementsPage` agar streaming chunk AI maupun perubahan search/badge tidak me-rebuild seluruh halaman.
  - Ekstraksi item daftar dan komponen UI menjadi `StatelessWidget` berkonstruktor `const` (`_AnnouncementCard`, `_NoteCard`, `_PaginationLoader`, `_InitialEmptyState`, `_DetailBody`), mengganti `MediaQuery.of(context)` menjadi `MediaQuery.sizeOf(context)`, serta mengubah closure anonim di `build()` menjadi method tear-off.
  - Pembungkusan card daftar, gambar, dan indikator animasi (`CircularProgressIndicator`/`LinearProgressIndicator`) dengan `RepaintBoundary`.
- **Lazy Loading, Pagination & Gambar (`domain/`, `data/`, `presentation/`):**
  - Implementasi **Infinite Scroll Pagination** menggunakan `ListView.builder` dan `ScrollController` (trigger `pixels >= maxScrollExtent - 200` dengan guard `isInitialLoading`, `isLoadingMore`, `hasMore`) pada `AnnouncementsPage`.
  - Pemuatan gambar jaringan dengan `CachedNetworkImage` (`memCacheWidth`, `memCacheHeight`, `fadeInDuration`, placeholder ringan, dan `errorWidget`).
  - Penambahan indeks SQLite (`idx_notes_updated_at`, `idx_notes_dirty`, dan `idx_announcements_id`).
- **Jaringan & Caching (`core/network/`, `data/`):**
  - Strategi **Stale-While-Revalidate (SWR)** pada `AnnouncementRepositoryImpl` (`watchAnnouncements`) dengan SQLite cache lokal (`AnnouncementLocalCacheDataSource`) + fallback offline otomatis.
  - Factory `Dio` terpusat (`DioFactory`) dengan `connectTimeout`, `receiveTimeout`, header `Accept-Encoding: gzip`, serta `RetryInterceptor` (`1s, 2s, 5s`).
  - Bounded LRU cache (maksimal 50 entri) pada `AiLocalCacheDataSource` untuk mencegah duplikasi I/O disk dan pertumbuhan memori tak terbatas.
- **Memory Hygiene (`presentation/`):**
  - Perbaikan kebocoran `TextEditingController` pada dialog Notes dengan mengekstrak `_NoteEditorDialog` (`StatefulWidget`) beserta pemanggilan `.dispose()`.
  - Pembersihan `ScrollController`, `TextEditingController`, `removeListener`, dan pembatalan `StreamSubscription` melalui `dispose()` / `ref.onDispose`.

---

## Struktur Direktori Utama

```text
11-week-11-performance-optimization/
├── docs/
│   ├── performance-findings.md      # Audit statis awal & metrik baseline aktual
│   └── performance-report.md        # Laporan perbandingan Before vs After & refleksi
├── screenshots/
│   ├── before-profile.png           # Capture DevTools Performance (baseline)
│   ├── before-memory.png            # Capture DevTools Memory (baseline)
│   ├── after-profile.png            # Capture DevTools Performance (sesudah optimasi)
│   └── after-memory.png             # Capture DevTools Memory (sesudah optimasi)
├── lib/
│   ├── core/
│   │   ├── failures.dart            # Pure Dart failures
│   │   ├── format.dart              # Pure Dart utilities
│   │   └── network/
│   │       ├── dio_factory.dart     # Konfigurasi Dio (timeouts, gzip, retry)
│   │       └── retry_interceptor.dart
│   └── features/
│       ├── announcements/           # domain/ (Pure Dart), data/ (SWR + SQLite), presentation/ (Infinite scroll + CachedNetworkImage)
│       ├── notes/                   # domain/ (Pure Dart), data/ (SQLite indexed), presentation/ (.select + _NoteEditorDialog dispose)
│       └── ai_assistant/            # domain/ (Pure Dart), data/ (Dio Retry + bounded cache), presentation/ (.select + RepaintBoundary)
└── test/
    ├── announcements_test.dart
    ├── performance_optimization_test.dart
    └── ...                          # 42 unit & widget tests
```

---

## Cara Menjalankan Profiling

```powershell
cd "11-week-11-performance-optimization"
flutter pub get
flutter run --profile
```

Buka **Flutter DevTools** (tab *Performance* & *Memory*). Bukti hasil profiling sebelum dan sesudah optimasi tersimpan di `screenshots/` (`before-profile.png`, `before-memory.png`, `after-profile.png`, `after-memory.png`) dan dirangkum dalam [docs/performance-report.md](./docs/performance-report.md).

---

## Bukti Verifikasi (`flutter analyze` & `flutter test`)

### `flutter analyze`
```text
Analyzing 11-week-11-performance-optimization...
No issues found! (ran in 12.5s)
```

### `flutter test`
```text
00:15 +42: All tests passed!
```
Seluruh 42 pengujian (termasuk unit test `RetryInterceptor` + `Accept-Encoding: gzip`, *Stale-While-Revalidate* `AnnouncementRepositoryImpl`, dan widget test *Infinite Scroll Pagination* pada `AnnouncementsPage`) lulus dengan 0 error.
