# Laporan Optimasi Performa Aplikasi Flutter — Minggu 11

**Proyek:** `11-week-11-performance-optimization/` (Clean Architecture: Notes, Campus Announcements, & AI Assistant)  
**Perangkat Uji Baseline:** Redmi Note 9 Pro (`arm64 (64 bit) android`, Engine: **Impeller**)  
**Referensi Dokumentasi:**
- Temuan Audit Awal: [`performance-findings.md`](./performance-findings.md)
- Profil Baseline (Before): [`../screenshots/before-profile.png`](../screenshots/before-profile.png) & [`../screenshots/before-memory.png`](../screenshots/before-memory.png)
- Profil Sesudah Optimasi (After): [`../screenshots/after-profile.png`](../screenshots/after-profile.png) & [`../screenshots/after-memory.png`](../screenshots/after-memory.png)

---

## 1. Tabel Perbandingan Metrik (Before vs After)

> **Sumber Pengukuran:** Seluruh metrik di bawah diambil langsung dari tangkapan layar **Flutter DevTools** pada perangkat **Redmi Note 9 Pro** (`arm64 (64 bit) android`, Engine: **Impeller**).

| Metrik DevTools | Baseline (Before) — [`before-profile.png`](../screenshots/before-profile.png) & [`before-memory.png`](../screenshots/before-memory.png) | Sesudah Optimasi (After) — [`after-profile.png`](../screenshots/after-profile.png) & [`after-memory.png`](../screenshots/after-memory.png) |
| :--- | :--- | :--- |
| **Kondisi Grafik Frame pada Jendela Tangkap** | Frame `#541` memicu **"UI Jank Detected"** (bar jank merah/oranye; badge tab `1` -> `2`) | **`0` jank frame** pada seluruh jendela grafik `#751–#797` (*No suggestions for this frame - no jank detected*; badge sesi tab `7` dari transisi awal) |
| **Frame Sampel (UI & Raster Breakdown)** | Frame `#541`: **UI `17.5 ms`** (`Build 2.3 ms`, `Layout 13.2 ms`, `Paint 2.0 ms`) + **Raster `10.2 ms`** (total `> 27 ms`) | Frame `#797`: **UI `~0.4 ms`** (`Build 0.1 ms`, `Layout 0.3 ms`) + **Raster `4.6 ms`** (total `~5.0 ms`, semua bar `< 7 ms`) |
| **Rata-rata FPS & Sebaran Frame** | `60 FPS (average)`; mayoritas frame normal `< 7 ms` dengan spike jank `#541` | `60 FPS (average)`; seluruh frame `#751–#797` konsisten rata di bawah `7 ms` |
| **Dart Heap (`All Classes`)** | **`12.8 MB`** (`Matrix4`: 149 inst. / `2.3 KB`, `ProviderProviderSubscription`: 21 inst. / `1.6 KB`, `$Observable`: 21 inst. / `1.3 KB`, `$Ref`: 19 inst. / `1.2 KB`, `$ProviderElement`: 11 inst. / `1.2 KB`) | **`12.9 MB`** (`Matrix4`: **14 inst.** / `0.2 KB`, `ProviderProviderSubscription`: **14 inst.** / `1.1 KB`, `$Observable`: **8 inst.** / `0.5 KB`, `$Ref`: **8 inst.** / `0.5 KB`, `$ProviderElement`: **4 inst.** / `0.4 KB`) |
| **Memori Proses Android (RSS Chart)** | ~`170–180 MB` (garis oranye di bawah `200M`) | ~`210–230 MB` (garis oranye sedikit di atas `200M`, mencakup image cache & SQLite aktif saat scroll) |
| **Bukti Screenshot** | [`../screenshots/before-profile.png`](../screenshots/before-profile.png), [`../screenshots/before-memory.png`](../screenshots/before-memory.png) | [`../screenshots/after-profile.png`](../screenshots/after-profile.png), [`../screenshots/after-memory.png`](../screenshots/after-memory.png) |

---

## 2. Rincian Teknis Optimasi & Alasan Arsitektural

Seluruh perubahan menjaga **sterilitas Clean Architecture**:
- **`domain/` (100% Pure Dart):** Hanya berisi entitas murni (`Announcement` dengan field opsional `imageUrl`), kontrak repository (`AnnouncementRepository` beserta record `AnnouncementPageResult`), dan use case (`GetAnnouncements.call` & `GetAnnouncements.watch`). Tidak ada satu pun import `package:flutter`, `dio`, `sqflite`, atau `cached_network_image` di `domain/`.
- **`data/` (Caching, Dio Interceptors, SQLite Indexing):** Menangani detail teknis jaringan, *Stale-While-Revalidate*, dan basis data lokal.
- **`presentation/` (Rebuild Isolation, Lazy List, Images, Memory Hygiene):** Menangani efisiensi rendering widget, state subscription, pagination scroll, dan pembersihan controller/listener.

### 2.1 Optimasi CPU & Widget Rebuild (`presentation/`)
1. **Isolasi State Riverpod dengan `.select(...)` dan `Consumer`:**
   - Pada [`ai_chat_page.dart`](../lib/features/ai_assistant/presentation/pages/ai_chat_page.dart), pemantauan `ref.watch(aiChatProvider)` di root `build()` dihapus dan dipecah ke sub-widget `Consumer` spesifik: `_OfflineModeToggleButton` (`.select((s) => s.isOfflineMode)`), `_AiErrorBannerSlot` (`.select((s) => s.activeError)`), `_ChatMessageArea` (`.select((s) => s.messages)`), dan `_ChatInputBar` (`.select((s) => s.isStreaming)`). Dampaknya, chunk streaming AI tidak lagi memicu rebuild pada `AppBar`, `QuotaStatusBar`, maupun `TextField` input.
   - Pada [`quota_badge.dart`](../lib/features/ai_assistant/presentation/widgets/quota_badge.dart), `ref.watch(aiChatProvider).isOfflineMode` diganti menjadi `ref.watch(aiChatProvider.select((s) => s.isOfflineMode))`.
   - Pada [`notes_page.dart`](../lib/features/notes/presentation/pages/notes_page.dart) dan [`announcements_page.dart`](../lib/features/announcements/presentation/pages/announcements_page.dart), rebuild diisolasi ke `_DirtySyncActionButton`, `_NotesSearchBar`, `_NotesListBody`, `_StaleCacheBanner`, dan `_AnnouncementsBody`.
2. **Ekstraksi `StatelessWidget` dengan `const` Constructor & Eliminasi Closure Anonim:**
   - Item daftar yang sebelumnya inline panjang diekstrak menjadi `const _AnnouncementCard`, `const _NoteCard`, `const _PaginationLoader`, `const _InitialEmptyState`, dan `const _DetailBody`.
   - Callback UI dalam `build()` diarahkan ke method reference/tear-off (`_openAiChat`, `_refresh`, `_clearSearch`, `_openSettingsDialog`, `_clearChat`) agar tidak terus mengalokasikan closure objek baru di setiap rebuild.
   - Pada [`chat_bubble.dart`](../lib/features/ai_assistant/presentation/widgets/chat_bubble.dart), `MediaQuery.of(context).size.width` diganti menjadi `MediaQuery.sizeOf(context).width` agar perubahan `viewInsets` (keyboard muncul/tutup) tidak memicu rebuild seluruh bubble chat.
3. **Isolasi Area Repaint dengan `RepaintBoundary`:**
   - Setiap `_AnnouncementCard`, `_NoteCard`, `ChatBubble`, `_AnnouncementThumbnail`, `_DetailHeaderImage`, serta seluruh indikator progres animasi (`CircularProgressIndicator`, `LinearProgressIndicator`) dibungkus `RepaintBoundary` agar dirty raster layer dari animasi loading/scrolling tidak memaksa repaint pada widget tetangga.

### 2.2 Lazy Loading, Pagination & Optimasi Gambar (`domain/`, `data/`, `presentation/`)
1. **Pagination (*Infinite Scroll*) Berbasis `ScrollController`:**
   - [`announcements_page.dart`](../lib/features/announcements/presentation/pages/announcements_page.dart) menggunakan `ListView.builder` yang ramping dan `ScrollController` dengan ambang batas `position.pixels >= position.maxScrollExtent - 200` serta guard `!isInitialLoading && !isLoadingMore && hasMore` menuju `PaginatedAnnouncementsNotifier.loadNextPage()`.
   - [`announcement_repository_impl.dart`](../lib/features/announcements/data/repositories/announcement_repository_impl.dart) melayani pagination berbasis `page` dan `limit` (25 pengumuman pada adapter bawaan, 10 item per halaman).
2. **Optimasi Gambar Jaringan dengan `CachedNetworkImage`:**
   - Menggunakan paket `cached_network_image` pada `_AnnouncementThumbnail` (`memCacheWidth: 160`, `memCacheHeight: 160`) dan `_DetailHeaderImage` (`memCacheWidth: 720`, `memCacheHeight: 405`) dengan `fadeInDuration: const Duration(milliseconds: 200)`, placeholder `ColoredBox` ringan, dan `errorWidget` fallback.
   - Membatasi `memCacheWidth`/`memCacheHeight` mencegah decoder gambar menyimpan bitmap resolusi penuh di RAM sehingga mengurangi tekanan memori native dan rasterization spike.
3. **Indeks SQLite (`note_db.dart` & `announcement_local_cache_datasource.dart`):**
   - Menambahkan index `idx_notes_updated_at` dan `idx_notes_dirty` pada [`note_db.dart`](../lib/features/notes/data/datasources/note_db.dart) (migrasi versi 2) serta `idx_announcements_id` pada [`announcement_local_cache_datasource.dart`](../lib/features/announcements/data/datasources/announcement_local_cache_datasource.dart) agar pengurutan, pagination `LIMIT/OFFSET`, dan hitung dirty queue tetap cepat tanpa full-table scan.

### 2.3 Jaringan & Caching (`core/network/`, `data/`)
1. **Pola *Stale-While-Revalidate* (SWR) pada `AnnouncementRepositoryImpl`:**
   - Metode `watchAnnouncements()` langsung membaca cache SQLite lokal ([`announcement_local_cache_datasource.dart`](../lib/features/announcements/data/datasources/announcement_local_cache_datasource.dart)) dan meng-emit data cache terlebih dahulu (`isFromCache: true`) agar UI langsung tampil dalam hitungan milidetik.
   - Secara paralel/latar belakang, `_dio.get` mengambil data terbaru dari remote, memperbarui SQLite menggunakan transaksi batch (`clearExisting` saat force refresh), lalu meng-emit data segar (`isFromCache: false`). Bila offline/gagal, UI tetap menampilkan cache lokal secara mulus.
2. **Konfigurasi `Dio` Terpusat (`DioFactory` & `RetryInterceptor`):**
   - [`retry_interceptor.dart`](../lib/core/network/retry_interceptor.dart) dan [`dio_factory.dart`](../lib/core/network/dio_factory.dart) mengonfigurasi `connectTimeout: 10s`, `receiveTimeout: 15s` (15s/45s untuk SSE Gemini), header kompresi `Accept-Encoding: gzip`, serta mekanisme retry bertahap **`1s, 2s, 5s`** pada timeout, `SocketException`, HTTP `429`, dan `5xx`.
3. **Bounded In-Memory LRU Cache pada AI Assistant:**
   - [`ai_local_cache_datasource.dart`](../lib/features/ai_assistant/data/datasources/ai_local_cache_datasource.dart) menambahkan cache LRU di memori (`maxMemoryEntries = 50`) sehingga pengecekan cache ganda maupun cache web tidak membengkak tanpa batas dan menghindari I/O disk berulang.

### 2.4 Memory Hygiene (`presentation/`)
- **Perbaikan Kebocoran Dialog Catatan:** [`notes_page.dart`](../lib/features/notes/presentation/pages/notes_page.dart) mengekstrak `_NoteEditorDialog` menjadi `StatefulWidget` terpisah agar `_titleCtrl` dan `_bodyCtrl` pasti di-`.dispose()` saat dialog ditutup.
- **Pembersihan Controller, Listener & Stream:** `AnnouncementsPage` memanggil `_scrollController.removeListener(_onScroll)` lalu `_scrollController.dispose()`; `NotesPage` dan `AiChatPage` men-dispose `TextEditingController` dan `ScrollController` pada `@override void dispose()`; `PaginatedAnnouncementsNotifier` membatalkan `StreamSubscription` melalui `ref.onDispose`.

---

## 3. Jawaban Refleksi Modul Minggu 11

1. **Apa perbedaan jank pada *UI Thread* dan *Raster Thread*, dan bagaimana temuan baseline `before-profile.png` merepresentasikannya?**  
   *UI Thread* mengeksekusi kode Dart (pemanggilan `build()`, algoritma `layout`, pembuatan *display list* di `paint()`), sedangkan *Raster Thread* (GPU thread) menerjemahkan *display list* tersebut menjadi piksel di layar (komposisi layer, tekstur, bayangan, dekode gambar). Pada [`before-profile.png`](../screenshots/before-profile.png), Frame `#541` menunjukkan jank dominan di **UI Thread sebesar `17.5 ms`** (`Layout 13.2 ms` — sangat tinggi karena rebuild pohon widget besar & layout pass dalam `build()`), sementara **Raster Thread sebesar `10.2 ms`**, sehingga gabungan keduanya melewati frame budget `16.6 ms` untuk target `60 FPS`. Isolasi rebuild via `.select(...)`, `const` widget, `MediaQuery.sizeOf`, serta `RepaintBoundary` menekan kerja kedua thread secara terpisah.

2. **Mengapa strategi *Stale-While-Revalidate* (SWR) dan `RetryInterceptor` (`1s, 2s, 5s`) penting bagi pengalaman pengguna mobile?**  
   Pada jaringan mobile yang fluktuatif, menunggu round-trip API penuh sebelum menampilkan daftar pengumuman membuat pengguna menatap *loading spinner* berulang kali. Dengan SWR, cache lokal SQLite langsung mengisi layar hampir seketika (*perceived latency* mendekati 0 ms), sementara `Dio` menyegarkan data di latar belakang lengkap dengan kompresi `Accept-Encoding: gzip` (menghemat bandwidth dan waktu transfer) serta `RetryInterceptor` untuk pulih otomatis dari gangguan transien tanpa langsung melempar layar error ke pengguna.

3. **Mengapa `ListView.builder` + *Infinite Scroll* + `memCacheWidth`/`memCacheHeight` wajib diterapkan bersamaan pada daftar berisi gambar?**  
   `ListView.builder` hanya membangun elemen yang berada di dalam viewport (plus area `cacheExtent`), namun tanpa pagination seluruh data JSON/SQLite tetap diambil sekaligus ke RAM. Sebaliknya, pagination membatasi muatan awal menjadi 10 item per halaman, dan ketika gambar dimuat lewat `CachedNetworkImage`, parameter `memCacheWidth`/`memCacheHeight` memaksa mesin gambar men-decode bitmap sesuai ukuran tampilannya alih-alih resolusi asli kamera/server—mencegah lonjakan heap memori serta *Raster Thread hitch* saat scrolling cepat pada perangkat seperti Redmi Note 9 Pro.

4. **Mengapa *Memory Hygiene* (`dispose()` & `removeListener()`) dan pemisahan lapisan Clean Architecture saling mendukung?**  
   Controller (`ScrollController`, `TextEditingController`) dan `StreamSubscription` mendaftarkan callback pada objek observable yang lebih panjang umur (seperti `ScrollPosition` atau `Stream` provider). Jika tidak dilepas dengan `removeListener()` / `cancel()` dan `.dispose()`—seperti kebocoran dua controller di `_showNoteDialog` sebelum optimasi—referensi terhadap `State` dan seluruh subtree widgetnya tertahan di Dart Heap dan memicu *memory leak* serta GC pause. Dengan menjaga lapisan `domain/` tetap 100% Pure Dart, semua *resource lifecycle* (controller, cache SQLite, dan interceptor jaringan) terisolasi rapi di `presentation/` dan `data/`, mudah diuji melalui fake/mock test, tanpa mencemari logika bisnis aplikasi.

