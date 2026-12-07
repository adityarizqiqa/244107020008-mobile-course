# AI-Assisted Development Log (Minggu 10: AI Feature Integration)

**Mata Kuliah:** Pemrograman Mobile (Semester 5)  
**Topik:** Minggu 10 - Integrasi Fitur AI (AI Campus Chat Assistant)  
**Mahasiswa:** Aditya Rizqiqa Ramadhan (NIM: 244107020008 / TI-3E)  
**Model Target:** Google Gemini (`gemini-3.5-flash-lite` via SSE Streaming API)

---

## 1. System Prompt & Guardrails Resmi

System prompt berikut disuntikkan melalui field `system_instruction` pada payload Gemini API agar setiap respons konsisten, ringkas, kontekstual, dan aman terhadap data sensitif:

```text
Kamu adalah asisten kampus yang ramah dan membantu. Jawab dalam Bahasa Indonesia secara ringkas maksimal 3 kalimat berdasarkan konteks kampus yang diberikan. Tolak permintaan yang meminta data pribadi sensitif.
```

---

## 2. Contoh User Prompt & Context Injection Terkendali

### Contoh Input Pengguna (Sebelum Sanitasi PII):
```text
Tolong ringkas catatan UTS saya, dan hubungi saya di 081234567890 atau aditya@polinema.ac.id serta NIK 3573012345678901 jika ada jadwal susulan.
```

### Hasil Sanitasi (`SanitizePrompt`):
```text
Tolong ringkas catatan UTS saya, dan hubungi saya di [DATA_DISENSOR] atau [DATA_DISENSOR] serta NIK [DATA_DISENSOR] jika ada jadwal susulan.
```

### Konteks Kampus Terkendali yang Dikirim (`buildCampusContext`):
```text
CATATAN PENGGUNA:
- Persiapan UTS Mobile: Pelajari Riverpod dan Clean Architecture.

PENGUMUMAN KAMPUS:
- [Akademik] Jadwal UTS Ganjil: Diberitahukan kepada seluruh mahasiswa JTI bahwa UTS dilaksanakan mulai tanggal 19 Oktober secara luring...
```

---

## 3. Contoh Output Awal AI (Simulasi & Verifikasi Streaming SSE)

### Output Awal AI (Streaming Chunks):
```text
Berdasarkan catatan Anda, fokus persiapan UTS Mobile adalah mempelajari Riverpod dan Clean Architecture. Sesuai pengumuman akademik, UTS akan dilaksanakan secara luring mulai tanggal 19 Oktober. Mohon maaf, saya tidak memproses atau menyimpan data pribadi sensitif seperti nomor telepon, email, maupun NIK.
```

---

## 4. Catatan Verifikasi & Refactoring Kode (Human-in-the-Loop)

| Area Evaluasi | Temuan Awal / Potensi Masalah | Perbaikan & Keputusan Arsitektur |
|---|---|---|
| **Keamanan Kredensial API** | Risiko menempatkan API Key di URL query string (`?key=...`) atau hardcode konstanta. | API Key disimpan di `FlutterSecureStorage` (`gemini_api_key`) via `AiSettingsDialog` dan dikirim melalui header HTTP `x-goog-api-key`. |
| **Sterilitas Domain Layer** | Menjaga agar logic `SendChatMessage` dan `SanitizePrompt` tidak mengimpor `dio`, `sqflite`, atau `flutter`. | Seluruh kontrak diabstraksikan via `AiRepository` dengan tipe return Dart 3 Records & `sealed class Failure` murni. |
| **Kompatibilitas Riverpod 3.x** | State chat dan async key tidak boleh memakai `StateProvider` atau `StateNotifierProvider` (dihapus di v3). | Menggunakan `AiChatNotifier extends Notifier<AiChatState>` dan `ApiKeyNotifier` / `AiQuotaNotifier extends AsyncNotifier`. |
| **Manajemen Biaya & Kuota** | Panggilan berulang untuk pertanyaan sama memboroskan kuota dan token. | Ditambahkan SHA-256 cache lookup di SQLite (`ai_cache`) yang mengembalikan jawaban instan (*"Dari Cache Lokal"*) tanpa memotong kuota harian (batas 20 request/hari). |
| **Resiliensi Offline & Error** | Aplikasi tidak boleh hang jika internet mati (`SocketException`), API key salah (`401`/`403`), atau rate limit (`429`). | Disediakan `AiErrorBanner` dengan tombol **"Coba Lagi"** dan **"Gunakan Mode Offline"** yang otomatis melakukan keyword matching pada daftar `Notes` dan `Announcements` lokal. |

