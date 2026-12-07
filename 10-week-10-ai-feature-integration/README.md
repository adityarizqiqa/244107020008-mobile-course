# Laporan Praktikum Minggu 10: AI Feature Integration (AI Campus Chat Assistant)

**Mata Kuliah:** Pemrograman Mobile (Semester 5)  
**Program Studi:** D-IV Teknik Informatika, Jurusan Teknologi Informasi  
**Politeknik Negeri Malang**

---

## 👤 Identitas Mahasiswa

* **Nama Lengkap:** Aditya Rizqiqa Ramadhan
* **NIM:** 244107020008
* **Kelas:** TI-3E
* **Tautan Jobsheet:** [Modul Codelab Minggu 10 - Integrasi Fitur AI](https://jti-polinema.github.io/flutter-codelab/10-minggu-10-ai-feature-integration/index.html)
* **Repositori GitHub:** `https://github.com/adityarizqiqa/244107020008-mobile-course`

---

## 🎯 1. Deskripsi Fitur & Arsitektur Integrasi AI

Modul Minggu 10 mengintegrasikan fitur **AI Campus Chat Assistant** (`lib/features/ai_assistant/`) ke dalam aplikasi **Track Notes & Campus Announcements** dengan pendekatan **Feature-First Clean Architecture**, **Riverpod 3.x** (`Notifier` / `AsyncNotifier`), dan **GoRouter** (`/ai-chat`).

### Fitur Utama yang Diimplementasikan:
1. **Streaming Response Real-Time (SSE):** Menghubungkan aplikasi ke Google Gemini API (`gemini-3.5-flash-lite:streamGenerateContent?alt=sse`) menggunakan `Dio` (`ResponseType.stream`) sehingga teks jawaban AI muncul bertahap dengan indikator typing/loading.
2. **Context Injection Terkendali:** Mengirim ringkasan catatan (`Notes`) dan pengumuman kampus (`Announcements`) terbaru yang dibatasi panjangnya (*token-efficient*) serta telah disanitasi dari data sensitif.
3. **Pengaturan API Key Aman:** Menyediakan dialog `AiSettingsDialog` untuk menyimpan, melihat status, dan menghapus kunci Gemini secara terenkripsi di `FlutterSecureStorage` dengan key `gemini_api_key` (tanpa hardcode API key di source code).
4. **PII Sanitizer & Guardrails:** Menyaring pola NIK (16 digit), nomor telepon (`08...` / `+62...`), dan email menjadi `[DATA_DISENSOR]` sebelum data keluar ke server AI.
5. **Local SQLite Cache & Quota Guard:** Menyimpan hash SHA-256 `(pertanyaan + konteks)` di SQLite (`ai_cache`) sehingga pertanyaan berulang langsung disajikan instan dengan badge **"Dari Cache Lokal"** tanpa memotong kuota harian (maksimal **20 request/hari**).
6. **Error Handling & Mode Offline Fallback:** Menangani error `401`/`403` (`UnauthorizedFailure`), `429` (`QuotaExceededFailure`), dan jaringan putus (`OfflineFailure` / `SocketException`) melalui banner ramah dengan tombol **"Coba Lagi"** dan **"Gunakan Mode Offline"** yang otomatis melakukan pencarian lokal terhadap `Notes` & `Announcements`.

### Diagram Arsitektur Clean Architecture (`ai_assistant`):
```mermaid
flowchart TD
    subgraph Presentation["Presentation Layer (UI & Riverpod 3.x)"]
        Page["AiChatPage + AiSettingsDialog + AiErrorBanner"]
        Notif["AiChatNotifier / ApiKeyNotifier / AiQuotaNotifier"]
    end

    subgraph Domain["Domain Layer (100% Pure Dart SDK)"]
        Entity["ChatMessage & AiQuotaStatus"]
        RepoIf["AiRepository (Abstract Contract)"]
        UC["SendChatMessage / SanitizePrompt / ManageApiKey"]
    end

    subgraph Data["Data Layer (External & Local Persistence)"]
        Remote["GeminiRemoteDataSource (Dio SSE Stream)"]
        Cache["AiLocalCacheDataSource (SQLite Cache & Daily Quota)"]
        Secure["ApiKeySecureStorage (FlutterSecureStorage)"]
        RepoImpl["AiRepositoryImpl"]
    end

    Page -->|watch & read| Notif
    Notif -->|call| UC
    UC -->|uses| RepoIf
    RepoImpl -->|implements| RepoIf
    RepoImpl --> Remote
    RepoImpl --> Cache
    RepoImpl --> Secure
```

---

## 🛡️ 2. Tabel Risiko & Mitigasi Privasi serta Biaya

| Kategori Risiko | Potensi Masalah | Strategi Mitigasi yang Diimplementasikan | Bukti Implementasi |
|---|---|---|---|
| **Kebocoran Kredensial** | API Key Gemini tertanam (*hardcoded*) di kode sumber dan terbaca via dekompilasi APK/Git publik. | API Key diinput oleh pengguna lewat `AiSettingsDialog`, disimpan terenkripsi menggunakan `FlutterSecureStorage` (`gemini_api_key`), dan dikirim melalui HTTP header `x-goog-api-key`. | [`api_key_secure_storage.dart`](lib/features/ai_assistant/data/datasources/api_key_secure_storage.dart) |
| **Kebocoran Data Pribadi (PII)** | Pengguna menuliskan NIK, nomor HP, atau email di prompt atau catatan lalu terkirim ke server LLM eksternal. | `SanitizePrompt` menyensor pola NIK 16 digit, nomor telepon Indonesia (`08...`/`+62...`), dan email menjadi `[DATA_DISENSOR]` sebelum dikirim ke API, baik di prompt maupun di context injection. | [`sanitize_prompt.dart`](lib/features/ai_assistant/domain/usecases/sanitize_prompt.dart) |
| **Pembengkakan Biaya Token (Cost Overrun)** | Pertanyaan identik dikirim berulang kali ke API atau konteks catatan yang dikirim terlalu panjang. | Cache jawaban berbasis hash SHA-256 di SQLite (`ai_cache`) dengan badge *"Dari Cache Lokal"*, pemotongan konteks (`take(5)` + `truncate`), `thinkingLevel: 'MINIMAL'`, dan `maxOutputTokens: 512`. | [`ai_local_cache_datasource.dart`](lib/features/ai_assistant/data/datasources/ai_local_cache_datasource.dart) |
| **Penyalahgunaan / Spam Request** | Pengguna mengirim ratusan permintaan AI dalam satu hari hingga melebihi batas tagihan. | Pembatasan kuota harian maksimal **20 request/hari** yang dicatat di tabel SQLite `ai_quota` lengkap dengan indikator sisa kuota di UI. | [`ai_repository_impl.dart`](lib/features/ai_assistant/data/repositories/ai_repository_impl.dart) |
| **Prompt Injection / Jawaban Melantur** | AI memberikan jawaban panjang, keluar konteks kampus, atau membocorkan instruksi sistem. | Penerapan `systemInstruction` yang membatasi jawaban maksimal 3 kalimat Bahasa Indonesia berdasarkan konteks kampus dan menolak permintaan data sensitif. | [`send_chat_message.dart`](lib/features/ai_assistant/domain/usecases/send_chat_message.dart) |
| **Kegagalan Jaringan / Rate Limit (429)** | Aplikasi hang atau crash saat internet mati (`SocketException`) atau limit API tercapai. | Pemetaan error deterministik ke `OfflineFailure`, `UnauthorizedFailure`, dan `QuotaExceededFailure` dengan banner tombol *"Coba Lagi"* & *"Gunakan Mode Offline"* (pencarian keyword lokal). | [`gemini_remote_datasource.dart`](lib/features/ai_assistant/data/datasources/gemini_remote_datasource.dart) |

---

## 📸 3. Bukti Tangkapan Layar Pengujian (`screenshots/`)

Dokumentasi hasil uji coba fitur **AI Campus Chat Assistant** tersimpan di direktori [`screenshots/`](screenshots/):

1. **Halaman Awal & Pengaturan API Key (`01-ai-chat-initial-and-settings.png`):**  
   ![Halaman Awal & Pengaturan API Key](screenshots/01-ai-chat-initial-and-settings.png)
2. **Streaming Response Gemini 3.5 Flash-Lite (`02-ai-chat-streaming.png`):**  
   ![Streaming Response Gemini](screenshots/02-ai-chat-streaming.png)
3. **PII Masking & Cache Lokal (`03-ai-pii-masking-and-cache-badge.png`):**  
   ![PII Masking & Cache Lokal](screenshots/03-ai-pii-masking-and-cache-badge.png)
4. **Error Banner & Mode Offline Fallback (`04-ai-error-banner-and-offline-fallback.png`):**  
   ![Error Banner & Mode Offline](screenshots/04-ai-error-banner-and-offline-fallback.png)

---

## 🧪 4. Hasil Eksekusi Mesin Hijau (Quality Gates)

Seluruh verifikasi otomatis telah dijalankan pada proyek `10-week-10-ai-feature-integration`:

### 1. Format Kode (`dart format`)
```text
PS 10-week-10-ai-feature-integration> dart format --output=none --set-exit-if-changed .
Formatted 50 files (0 changed) in 0.18 seconds.
```

### 2. Analisis Statis (`flutter analyze`)
```text
PS 10-week-10-ai-feature-integration> flutter analyze
Analyzing 10-week-10-ai-feature-integration...                  
No issues found! (ran in 31.9s)
```

### 3. Unit & Widget Test (`flutter test`)
```text
PS 10-week-10-ai-feature-integration> flutter test
00:10 +37: All tests passed!
```
*(Mencakup unit test `ai_sanitizer_and_usecase_test.dart`, `gemini_remote_datasource_test.dart`, widget test `ai_chat_widget_test.dart`, serta seluruh suite test Notes, Announcements, Core Format, dan Navigation Smoke Test).*

---

## 💭 5. Jawaban Pertanyaan Refleksi Modul Minggu 10

### 1. Mengapa API Key layanan AI tidak boleh di-hardcode di kode sumber Flutter, dan bagaimana pendekatan yang tepat untuk mengamankannya?
Hardcode API Key di dalam kode Dart (`const apiKey = 'AIza...'`) sangat berbahaya karena kode APK/IPA/Web mudah diekstrak melalui *reverse engineering* (`strings`, `jadx`, atau *DevTools Network/JS bundle*), serta berisiko terunggah ke repositori Git publik. Jika kunci bocor, pihak tidak bertanggung jawab dapat memakai kuota hingga menimbulkan tagihan finansial besar. Pendekatan yang tepat di klien edukasi/prototipe adalah membiarkan pengguna memasukkan kunci mereka sendiri dan menyimpannya di penyimpanan terenkripsi perangkat (`flutter_secure_storage` / Android Keystore / iOS Keychain) serta mengirimkannya melalui HTTP header (`x-goog-api-key`) alih-alih query URL. Untuk skala produksi publik, panggilan API wajib melewati *backend proxy server* sehingga API Key hanya berada di server.

### 2. Mengapa fitur streaming (SSE) dan error/offline fallback sangat penting dalam integrasi fitur AI di aplikasi mobile?
Model LLM membutuhkan waktu inferensi lebih lama dibanding endpoint CRUD biasa (sering kali 2–6 detik untuk jawaban lengkap). Dengan *Server-Sent Events* (SSE), aplikasi dapat menampilkan kata demi kata secara bertahap (*progressive rendering*) sehingga *perceived latency* terasa jauh lebih cepat dan responsif. Di sisi lain, perangkat mobile sangat rentan terhadap koneksi tidak stabil (`SocketException`), token/API key tidak valid (`401`/`403`), dan *rate limit* (`429`). Menyediakan pesan error yang ramah beserta tombol *"Coba Lagi"* dan *"Gunakan Mode Offline"* (pencarian keyword lokal pada Notes & Announcements) memastikan aplikasi tetap fungsional dan tidak membuat pengguna terjebak pada layar loading atau crash.

### 3. Bagaimana cara mengendalikan biaya token dan menjaga privasi pengguna saat menggunakan fitur context injection?
Pengendalian biaya dilakukan dengan tiga lapis: (1) **Local Response Caching** berbasis hash SHA-256 dari `(pertanyaan + konteks)` di SQLite sehingga pertanyaan yang sama langsung dijawab gratis dari cache lokal; (2) **Context Budgeting** dengan membatasi jumlah item catatan/pengumuman (`take(5)`), memotong panjang teks per item, dan menetapkan `maxOutputTokens`; serta (3) **Daily Quota Limiting** (misal maks 20 request/hari). Untuk privasi, diterapkan **PII Sanitizer** di domain layer menggunakan regex sebelum teks keluar dari perangkat, sehingga pola sensitif seperti NIK 16 digit, nomor telepon, dan alamat email otomatis disamarkan menjadi `[DATA_DISENSOR]`.

### 4. Kapan sebaiknya memilih Cloud LLM API (seperti Gemini API) dibandingkan On-Device AI / Machine Learning lokal di Flutter?
**Cloud LLM API** (seperti Gemini 3.5 Flash-Lite) lebih tepat ketika aplikasi membutuhkan penalaran bahasa alami yang kompleks, perangkuman multi-dokumen, pemahaman konteks luas, dan ukuran aplikasi harus tetap ringan tanpa membundel model ratusan MB–GB ke dalam APK. Sebaliknya, **On-Device AI** (seperti TensorFlow Lite, ML Kit, atau model kecil lokal) lebih tepat ketika fitur wajib berjalan 100% offline tanpa biaya API per request, membutuhkan latensi sangat rendah untuk tugas spesifik (misalnya OCR, deteksi wajah/objek kamera real-time, klasifikasi teks sederhana), atau memproses data sangat rahasia yang secara regulasi dilarang meninggalkan perangkat pengguna.

---

## 🛠️ 6. Panduan Menjalankan Aplikasi

```bash
cd 10-week-10-ai-feature-integration
flutter pub get
flutter analyze
flutter test
flutter run -d chrome
```

