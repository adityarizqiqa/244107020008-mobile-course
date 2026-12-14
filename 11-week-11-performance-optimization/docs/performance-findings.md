# Laporan Audit Performa Awal (Baseline) — Minggu 11

**Basis Project:** `10-week-10-ai-feature-integration/` -> disalin ke `11-week-11-performance-optimization/`  
**Status Fase:** Fase 1 — Audit Statis & Pengukuran Baseline (belum ada perubahan optimasi pada `lib/`)  
**Arsitektur:** Clean Architecture (`domain/` 100% Pure Dart, `data/` caching & Dio/SQLite, `presentation/` Riverpod & Flutter UI)

---

## 1. Metrik Baseline Aktual (Sebelum Optimasi)

> **Sumber Pengukuran:** `flutter run --profile` pada perangkat **Redmi Note 9 Pro** (`arm64 (64 bit) android`, Engine: **Impeller**) dengan **Flutter DevTools** (`../screenshots/before-profile.png` dan `../screenshots/before-memory.png`).

| Kategori Metrik | Parameter Pengukuran | Nilai Baseline (Before) | Target Setelah Optimasi |
| :--- | :--- | :--- | :--- |
| **Frame Rendering (UI & Raster)** | Jumlah Jank Frame Terdeteksi (Tab Performance) | `1` frame jank saat `before-profile.png` diambil (meningkat menjadi `2` pada tab Performance di `before-memory.png`); frame puncak terukur pada **Frame #541** | `0` frame jank |
| **Frame Rendering (UI & Raster)** | Rincian Frame Jank Puncak (#541) | **UI Phase:** `17.5 ms` (`Build 2.3 ms`, `Layout 13.2 ms`, `Paint 2.0 ms`) + **Raster Phase:** `10.2 ms` (Total gabungan `> 27 ms`, ditandai bar *Jank (slow frame)*) | UI `< 8 ms`, Raster `< 8 ms` |
| **Frame Timing** | FPS & Sebaran Frame pada Grafik | `60 FPS (average)`; mayoritas frame normal pada jendela grafik (#496–#540) berada di bawah `7 ms` (agregat rata-rata numerik tidak ditampilkan terpisah oleh DevTools) | Stabil `60 FPS` tanpa spike |
| **Memori (Dart Heap)** | Dart Heap (`All Classes` di `before-memory.png`) | **`12.8 MB`** (`Total Size: 12.8 MB`; top instance: `Matrix4` 149 / `2.3 KB`, `ProviderProviderSubscription` 21 / `1.6 KB`, `$Observable` 21 / `1.3 KB`) | Stabil, tanpa kebocoran saat dialog/navigasi berulang |
| **Memori Proses (RSS)** | Grafik Memori Android (`before-memory.png`) | Garis oranye RSS berada di kisaran ~170–180 MB (tepat di bawah garis `200M`) | Tidak naik linear setelah navigasi berulang |
| **Screenshot DevTools** | Bukti profil sebelum optimasi | `screenshots/before-profile.png` & `screenshots/before-memory.png` | `screenshots/after-profile.png` & `screenshots/after-memory.png` |

---

## 2. Temuan Audit Statis Bottleneck Performa

### Kategori A — CPU & Widget Rebuild

#### Temuan 1: `ref.watch(aiChatProvider)` tanpa `.select(...)` memicu rebuild seluruh halaman chat saat streaming
- **File:**
  - `lib/features/ai_assistant/presentation/pages/ai_chat_page.dart` (baris `35–49`)
  - `lib/features/ai_assistant/presentation/widgets/quota_badge.dart` (baris `11–14`)
- **Potongan Kode Bermasalah:**
```dart
// ai_chat_page.dart:35-49
  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(aiChatProvider);

    return Scaffold(
      appBar: _buildAppBar(chatState),
      body: Column(
        children: [
          const QuotaStatusBar(),
          if (chatState.activeError != null) _buildErrorBanner(chatState),
          Expanded(child: _buildMessageArea(chatState.messages)),
          _buildInputBar(chatState.isStreaming),
        ],
      ),
    );
  }
```
```dart
// quota_badge.dart:11-14
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quotaAsync = ref.watch(aiQuotaProvider);
    final isOffline = ref.watch(aiChatProvider).isOfflineMode;
```
- **Dampak terhadap UI/Raster Thread & Memori:**
  Setiap potongan teks (SSE chunk) dari `AiChatNotifier._updateAssistantMessage` (`ai_providers.dart:252-272`) membuat list `messages` baru dan meng-emit `AiChatState` baru. Karena `AiChatPage` dan `QuotaStatusBar` melakukan `ref.watch(aiChatProvider)` secara utuh tanpa `.select(...)`, seluruh `Scaffold`, `AppBar`, `QuotaStatusBar`, `TextField` input, dan seluruh bubble chat di-rebuild pada setiap chunk streaming, membebani **UI Thread**.

---

#### Temuan 2: Item list besar inline tanpa ekstraksi `StatelessWidget` / `const`, lookup `Theme.of(context)` berulang, closure anonim di `build()`, dan absennya `RepaintBoundary`
- **File:**
  - `lib/features/announcements/presentation/pages/announcements_page.dart` (baris `69–176`)
  - `lib/features/notes/presentation/pages/notes_page.dart` (baris `206–251`)
  - `lib/features/ai_assistant/presentation/pages/ai_chat_page.dart` (baris `98–103`) & `lib/features/ai_assistant/presentation/widgets/chat_bubble.dart` (baris `18–21`)
- **Potongan Kode Bermasalah:**
```dart
// announcements_page.dart:69-109 (ringkasan baris bermasalah)
                  itemBuilder: (context, index) {
                    final item = announcements[index];
                    return Card(
                      elevation: 1.5,
                      ...
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          context.push('/announcements/${item.id}');
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            ...
                                      color: Theme.of(context)
                                          .colorScheme
                                          .secondaryContainer,
```
```dart
// chat_bubble.dart:18-21
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
```
- **Dampak terhadap UI/Raster Thread & Memori:**
  1. `AnnouncementsPage` merender tree `Card` sepanjang ~105 baris secara inline dalam `itemBuilder`, memanggil `Theme.of(context)` sebanyak 6 kali per item (baris `94, 104, 115, 137, 148, 157`), dan membuat closure anonim `onTap` baru pada setiap rebuild.
  2. `NotesPage._buildNoteCard` (baris `215–251`) berupa helper method alih-alih `StatelessWidget` terpisah sehingga tidak dapat di-skip rebuild-nya oleh Flutter element tree.
  3. `ChatBubble` memanggil `MediaQuery.of(context).size.width` (baris `20`) bukan `MediaQuery.sizeOf(context)`, sehingga setiap perubahan `MediaQuery` (seperti animasi muncul/hilangnya keyboard `viewInsets`) ikut memicu rebuild seluruh bubble chat.
  4. Item list (`Card` ber-shadow `elevation: 1.5` dan `ChatBubble` dengan `CircularProgressIndicator`/`LinearProgressIndicator` selama streaming) belum dibungkus `RepaintBoundary` secara eksplisit pada elemen animasi/kompleks, sehingga invalidasi repaint berisiko merembet ke layer tetangga pada **Raster Thread**.

---

#### Temuan 3: Search filter `NotesPage` tanpa debounce & `ref.watch` di root widget
- **File:**
  - `lib/features/notes/presentation/pages/notes_page.dart` (baris `39–41`, `115–117`)
  - `lib/features/notes/presentation/providers/notes_providers.dart` (baris `60–80`)
- **Potongan Kode Bermasalah:**
```dart
// notes_page.dart:39-41 & 115-117
    final notesState = ref.watch(filteredNotesProvider);
    final dirtyCount = ref.watch(dirtyCountProvider).value ?? 0;
    final query = ref.watch(searchQueryProvider);
...
        onChanged: (value) {
          ref.read(searchQueryProvider.notifier).setQuery(value);
        },
```
- **Dampak terhadap UI/Raster Thread & Memori:**
  Setiap ketikan satu huruf di kolom pencarian langsung memicu pembaruan `searchQueryProvider`, menjalankan ulang `filteredNotesProvider` (`searchNotes`), dan me-rebuild seluruh `NotesPage` (termasuk `AppBar`, badge `dirtyCount`, search bar, dan `FloatingActionButton`). Pada daftar catatan berukuran besar, hal ini meningkatkan beban **UI Thread** secara langsung saat mengetik cepat.

---

### Kategori B — Lazy Loading, Pagination & Gambar

#### Temuan 4: Belum adanya Pagination (*Infinite Scroll*), indeks SQLite, serta optimasi gambar jaringan (`CachedNetworkImage` + `memCacheWidth`/`memCacheHeight`)
- **File:**
  - `lib/features/announcements/presentation/pages/announcements_page.dart` (baris `62–70`)
  - `lib/features/announcements/data/repositories/announcement_repository_impl.dart` (baris `43–56`)
  - `lib/features/notes/data/repositories/note_repository_impl.dart` (baris `28–31`)
  - `lib/features/notes/data/datasources/note_db.dart` (baris `11–19`)
  - `pubspec.yaml` (baris `30–43`)
- **Potongan Kode Bermasalah:**
```dart
// note_repository_impl.dart:28-30
      final db = await openDb();
      final rows = await db.query('notes', orderBy: 'updated_at DESC');
      final notes = rows.map((r) => NoteModel.fromMap(r).toEntity()).toList();
```
```dart
// note_db.dart:11-19
      await db.execute('''
        CREATE TABLE notes(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          title TEXT NOT NULL,
          body TEXT NOT NULL DEFAULT '',
          updated_at TEXT NOT NULL,
          dirty INTEGER NOT NULL DEFAULT 0
        )
      ''');
```
- **Dampak terhadap UI/Raster Thread & Memori:**
  1. `AnnouncementsPage` dan `NotesPage` memuat dan memegang seluruh item sekaligus tanpa mekanisme pagination (`limit`/`offset` atau `page`, scroll threshold listener, dan footer loader *infinite scroll*).
  2. Tabel `notes` belum memiliki `INDEX` pada kolom `updated_at` dan `dirty`, sehingga `ORDER BY updated_at DESC` dan `WHERE dirty = 1` melakukan *full table scan* seiring bertambahnya data.
  3. Pengumuman saat ini hanya menampilkan teks/ikon (dan `pubspec.yaml` belum menyertakan `cached_network_image`). Ketika gambar thumbnail/banner pengumuman dimuat dari jaringan tanpa `CachedNetworkImage` serta parameter `memCacheWidth`/`memCacheHeight`, gambar resolusi penuh akan di-decode ke RAM dan di-upload ke GPU texture secara penuh, memicu lonjakan **Memori (heap/native image cache)** dan **Raster Thread jank** saat scrolling.
  4. `ListView.separated` pada `announcements_page.dart` dan `notes_page.dart` belum mengatur `cacheExtent` secara terukur untuk menyeimbangkan *pre-layout* item di luar viewport vs konsumsi memori, dan pada `announcements_page.dart` baris `110` & `163`, penggunaan `const Spacer()` bersama teks dinamis tanpa `Flexible`/`Expanded` berisiko memicu layout overflow atau multi-pass layout.

---

### Kategori C — Jaringan & Caching

#### Temuan 5: `Dio` pada `AnnouncementRepositoryImpl` tidak aktif, belum ada strategi *Cache-First* / *Stale-While-Revalidate*, tanpa `RetryInterceptor`, dan duplikasi cek cache AI
- **File:**
  - `lib/features/announcements/data/repositories/announcement_repository_impl.dart` (baris `8–78`)
  - `lib/features/ai_assistant/data/datasources/gemini_remote_datasource.dart` (baris `10–18`)
  - `lib/features/ai_assistant/domain/usecases/send_chat_message.dart` (baris `83–115`)
  - `lib/features/ai_assistant/data/repositories/ai_repository_impl.dart` (baris `47–55`)
- **Potongan Kode Bermasalah:**
```dart
// announcement_repository_impl.dart:8-12 & 43-49
class AnnouncementRepositoryImpl implements AnnouncementRepository {
  AnnouncementRepositoryImpl({Dio? dioClient}) : _dio = dioClient ?? Dio();

  // ignore: unused_field
  final Dio _dio;
...
  @override
  Future<({List<Announcement> announcements, Failure? failure})>
  getAnnouncements() async {
    try {
      // Mensimulasikan network delay realistis
      await Future<void>.delayed(const Duration(milliseconds: 300));
```
```dart
// send_chat_message.dart:83-115 vs ai_repository_impl.dart:47-55
// SendChatMessage memanggil _repository.getCachedResponse(...) terlebih dahulu,
// lalu saat miss memanggil _repository.streamChatResponse(...) yang kembali
// menghitung SHA-256 dan memanggil _safeReadCache(hash) untuk kedua kalinya.
```
- **Dampak terhadap Jaringan, Latensi & Memori:**
  1. `_dio` pada `AnnouncementRepositoryImpl` dideklarasikan namun tidak digunakan (`// ignore: unused_field`), tidak memiliki timeout `BaseOptions`, tidak memiliki `RetryInterceptor`, dan tidak menerapkan caching lokal (*Cache-First* atau *Stale-While-Revalidate* dengan TTL). Setiap kali `announcementsProvider` di-invalidate atau `announcementDetailProvider(id)` dibuka, UI selalu menunggu simulasi delay jaringan `300ms`/`150ms` baru.
  2. `GeminiRemoteDataSource` juga menginisialisasi `Dio` tanpa `RetryInterceptor` untuk error transien (`503`/timeout sebelum stream dimulai) maupun interceptor efisiensi payload/kompresi.
  3. Pada alur `SendChatMessage` -> `AiRepositoryImpl.streamChatResponse`, terjadi pengecekan cache SQLite dan hashing SHA-256 **dua kali** secara berurutan pada setiap cache miss, menambah I/O disk yang tidak perlu.

---

### Kategori D — Memori & Resource Lifecycle

#### Temuan 6: Kebocoran `TextEditingController` pada `NotesPage._showNoteDialog` dan cache in-memory tanpa batas ukuran (eviction)
- **File:**
  - `lib/features/notes/presentation/pages/notes_page.dart` (baris `273–310`)
  - `lib/features/ai_assistant/data/datasources/ai_local_cache_datasource.dart` (baris `39–40`, `66–78`)
- **Potongan Kode Bermasalah:**
```dart
// notes_page.dart:273-310
  void _showNoteDialog(BuildContext context, {Note? note}) {
    final titleCtrl = TextEditingController(text: note?.title ?? '');
    final bodyCtrl = TextEditingController(text: note?.body ?? '');
    final isEditing = note != null;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        ...
```
```dart
// ai_local_cache_datasource.dart:39-40
  static final Map<String, String> _webCache = {};
  static final Map<String, int> _webQuota = {};
```
- **Dampak terhadap Memori:**
  1. Setiap kali `_showNoteDialog` dipanggil (baik untuk tambah maupun edit catatan), dua objek `TextEditingController` baru dialokasikan sebagai variabel lokal dan **tidak pernah di-`.dispose()`** setelah `showDialog` selesai (baik ditekan Batal, Simpan, maupun *barrier dismiss*). Akibatnya `ChangeNotifier` dan listener internalnya terus bertahan/bocor di heap.
  2. `_webCache` dan tabel `ai_cache` tidak memiliki kebijakan batas kapasitas (LRU / max entries) atau kedaluwarsa (TTL), sehingga memori heap (pada Web) maupun ukuran database lokal (pada mobile) terus bertumbuh tanpa batas.

---

## 3. Rencana Tindak Lanjut (Fase 2 — Setelah Pengambilan Baseline Screenshot)

Optimasi berikut akan diterapkan setelah `screenshots/before-profile.png` diambil, dengan tetap menjaga **domain/ 100% Pure Dart**:
1. **CPU & Rebuild:** Memecah widget item menjadi `StatelessWidget` berkonstruktor `const`, menggunakan `ref.watch(...select(...))` pada `AiChatPage`, `QuotaStatusBar`, dan `NotesPage`, mengganti `MediaQuery.of(context)` dengan `MediaQuery.sizeOf(context)`, menambahkan debounce pada pencarian catatan, serta membungkus item dinamis/animasi dengan `RepaintBoundary`.
2. **Lazy Loading & Gambar:** Menambahkan pagination berbasis `ScrollController` (termasuk pembersihan di `dispose()`) pada daftar pengumuman/catatan, menambahkan indeks SQLite pada `note_db.dart`, serta mengintegrasikan `cached_network_image` dengan `memCacheWidth`/`memCacheHeight` untuk rendering gambar pengumuman yang efisien.
3. **Jaringan & Caching:** Menerapkan `Dio` client terkonfigurasi dengan `RetryInterceptor` dan strategi *Stale-While-Revalidate* / *Cache-First* pada `AnnouncementRepositoryImpl` serta menghapus duplikasi query cache di `AiRepositoryImpl`/`SendChatMessage`.
4. **Memori:** Memindahkan dialog tambah/edit catatan ke `StatefulWidget` dialog terpisah agar `titleCtrl` dan `bodyCtrl` wajib di-`dispose()`, memastikan semua `ScrollController`/`Timer` (debounce) dibersihkan di `dispose()`, dan menambahkan batas LRU/TTL pada cache AI.

