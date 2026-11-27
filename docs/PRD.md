# Product Requirements Document (PRD) — KopiKita Pre-Order System

## 1. Informasi Dokumen & Ringkasan Eksekutif

| Atribut             | Detail                                                                                                                                                                |
| ------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Nama Produk         | KopiKita Pre-Order System                                                                                                                                             |
| Versi Dokumen       | 1.3 — MVP + Penggantian Fonnte WhatsApp dengan Mobile Push Notification (FCM)                                                                                                   |
| Tanggal             | 23 November 2026 (revisi 1.1: 25 November 2026; revisi 1.2: 26 November 2026; revisi 1.3: 27 November 2026)                                                                     |
| Target Rilis        | Fase 1 (MVP) — Operasional 3 Outlet Perkantoran                                                                                                                                 |
| Tech Stack          | Laravel API (Backend), React (Web Barista/Admin), Flutter (Mobile Pelanggan), MySQL (Database), SMTP Email (OTP reset password), Firebase Cloud Messaging / FCM HTTP v1 API (push notification mobile) |
| Bahasa & Zona Waktu | Bahasa Indonesia · `Asia/Jakarta` (WIB / UTC+7)                                                                                                                       |

### 1.0 Catatan Revisi 1.1 (25 November 2026)

| Area                         | Perubahan                                                                                                                                                                                       |
| ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Administrasi (Admin)         | CRUD **outlet**; CRUD **user** (barista CRUD penuh, pelanggan baca saja); CRUD **kategori** (FR-W07, FR-W08, FR-W09, BR-08).                                                                    |
| Riwayat pesanan              | Admin melihat semua outlet, barista hanya outlet miliknya (FR-W06).                                                                                                                             |
| Pengaturan akun (semua role) | Ubah profil (nama, foto profil, email, nomor HP) dan ganti password (FR-M08, FR-W10).                                                                                                           |
| Reset password (semua role)  | Lupa password via **OTP email** dengan rate limit berlapis (FR-M09, FR-W11, BR-09).                                                                                                             |
| Notifikasi                   | WhatsApp otomatis ke pelanggan saat pesanan ditandai `SELESAI`, memakai **Fonnte** (FR-M10, BR-10).                                                                                             |
| Dampak ke aturan lama        | Jumlah outlet tidak lagi tetap 3 (seed awal 3, dapat ditambah Admin); jam operasional dibaca per outlet (BR-07); total endpoint API menjadi **39**; ada 16 skenario QA baru (QA-15 s.d. QA-30). |

### 1.0b Catatan Revisi 1.2 (26 November 2026)

| Area                        | Perubahan                                                                                                                                                                                                                                                                                                                            |
| --------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| Reset password (BR-09)      | Alur 3 langkah → **2 langkah**: `forgot-password` → `reset-password` (OTP + password baru + konfirmasi dalam satu request). Endpoint `verify-reset-otp`, konsep `reset_token`, dan error `RESET_TOKEN_INVALID` dihapus. Tabel `password_reset_otps` dirampingkan (`email` PK, `otp_hash`, `attempts`, `expires_at`, `last_sent_at`). |
| Notifikasi WhatsApp (BR-10) | Pemicu pindah ke **`DIPROSES → SIAP_DIAMBIL`**. Tabel `whatsapp_notifications` dihapus; idempotensi dijamin dispatch tunggal oleh state machine; kegagalan best-effort (retry job + `failed_jobs`, tanpa error ke pelanggan). Template pesan baru memuat daftar item snapshot.                                                       |
| Dampak                      | Total endpoint **38**; total tabel aplikasi **9**; QA-25 s.d. QA-30, FR-M09/FR-M10/FR-W11, helper text nomor HP, dan matriks risiko disesuaikan.                                                                                                                                                                                     |

### 1.0c Catatan Revisi 1.3 (27 November 2026)

| Area                         | Perubahan                                                                                                                                                                                                                                                                     |
| ---------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Pembatalan Fonnte WhatsApp   | Integrasi Fonnte WhatsApp Gateway dibatalkan sepenuhnya. Nomor HP pelanggan tetap wajib untuk kontak darurat/pembatalan oleh barista (BR-04) dengan helper text baru.                                                                                                          |
| Push Notification Mobile (BR-10) | Diganti menjadi **Mobile Push Notification via FCM HTTP v1 API** (target MVP Android terlebih dahulu; `platform` mendukung `android\|ios`, sertifikat APNs iOS pasca-MVP). Pemicu: transisi **`DIPROSES → SIAP_DIAMBIL`** dan **`MENUNGGU → DIBATALKAN` oleh barista/admin**. |
| Device Token & UX Mobile     | Tambah tabel `user_device_tokens` (multi-device, auto-reassign, auto-prune `UNREGISTERED`) dan 2 endpoint (`POST /device-tokens`, `DELETE /device-tokens`). Mobile menampilkan heads-up foreground + auto-refresh, deep-link ke tiket pesanan, serta fallback polling 5–10 detik. |
| Dampak                       | Total endpoint **40**; total tabel aplikasi **10**; QA-28 s.d. QA-31, FR-M08/FR-M10, BR-09/BR-10, Out-of-Scope, matriks risiko, dan issue baru `MOB-07` ditambahkan.                                                                                                        |

### 1.1 Latar Belakang & Pernyataan Masalah

KopiKita mengoperasikan 3 outlet kopi di gedung perkantoran. Pada jam sibuk pagi (08.00 WIB, saat karyawan tiba dan mulai bekerja) dan jam istirahat siang (12.00 WIB), antrean pemesanan langsung di kasir mengular hingga 20 menit. Kondisi ini mengakibatkan:

- Karyawan dengan waktu istirahat terbatas membatalkan niat membeli kopi (_lost sales_).
- Area depan outlet menjadi padat karena pelanggan menunggu pemesanan dan peracikan di tempat.
- Barista mengalami lonjakan pencatatan pesanan manual sekaligus peracikan di jam yang sama.

### 1.2 Solusi & Nilai Produk

Membangun sistem **Pre-Order Terintegrasi** dengan dua antarmuka utama yang terhubung ke satu backend terpusat:

1. **Aplikasi Mobile Pelanggan (Flutter):** Karyawan dapat memilih outlet, melihat ketersediaan menu secara langsung, membuat pesanan pre-order sebelum tiba di outlet, memantau status pesanan dari meja kerja, membatalkan pesanan selama belum diproses, dan mengambil pesanan dengan cepat menggunakan kode pengambilan 6 karakter. Pelanggan juga menerima push notification otomatis di aplikasi mobile saat pesanan **siap diambil** atau **dibatalkan oleh barista**, dapat mengatur profil, dan mereset password lewat OTP email.
2. **Dashboard Web Barista/Admin (React):** Barista dapat memantau antrean pesanan masuk per outlet secara tertib, memajukan status pesanan langkah demi langkah tanpa kesalahan alur, serta menandai menu habis secara instan. Admin dapat mengelola katalog menu & kategori, outlet, akun barista, memantau akun pelanggan (baca saja), serta melihat riwayat pesanan di seluruh outlet.
3. **Backend API & Database (Laravel + MySQL) + Mock API:** Seluruh aturan bisnis (BR-01 s.d. BR-10) ditegakkan secara ketat di sisi server (_server-authoritative_), didukung Mock API berbasis kontrak agar tim mobile dan web dapat bekerja paralel sejak hari pertama.

### 1.3 Tujuan & Metrik Keberhasilan (KPI)

| Kategori             | Metrik                                                                                                    | Baseline Saat Ini     | Target MVP (Pasca-Rilis 30 Hari)                         |
| -------------------- | --------------------------------------------------------------------------------------------------------- | --------------------- | -------------------------------------------------------- |
| Kecepatan Layanan    | Rata-rata waktu tunggu pelanggan di outlet pada jam sibuk (08.00 & 12.00)                                 | ~20 menit             | **< 3–5 menit** saat pengambilan pre-order               |
| Adopsi Produk        | Persentase pesanan jam sibuk yang masuk melalui aplikasi pre-order                                        | 0% (100% antre fisik) | **≥ 40%** dari total transaksi jam sibuk                 |
| Respons Operasional  | Waktu respon barista dari `MENUNGGU` ke `DIPROSES`                                                        | Tidak terukur         | **< 2 menit** (median pada jam sibuk)                    |
| Akurasi Serah Terima | Tingkat kesalahan penyerahan pesanan di outlet                                                            | Manual                | **< 1%** (diverifikasi kode pengambilan 6 karakter)      |
| Kepatuhan Bisnis     | Pelanggaran terhadap 7 aturan bisnis pemesanan BR-01–BR-07 (stok habis, jam buka, kuota, transisi status) | N/A                   | **0% pelanggaran** di produksi (100% lolos uji otomatis) |

## 2. Ruang Lingkup Produk

### 2.1 Termasuk dalam Ruang Lingkup (In-Scope — MVP / Fase 1)

**Aplikasi Mobile Pelanggan (Flutter):**

- Autentikasi pelanggan (registrasi, login, logout, profil dasar, reset password via OTP email).
- Pemilihan salah satu outlet aktif (seed awal 3 outlet, Admin dapat menambah) beserta status operasional (`BUKA` / `TUTUP` berdasarkan jam operasional outlet, default 07.00–17.00 WIB).
- Eksplorasi katalog 12 menu dalam 4 kategori, lengkap dengan indikator stok "Habis".
- Keranjang belanja (satu outlet per pesanan, batas maksimal 5 porsi per menu).
- Pembuatan pesanan pre-order dan penerbitan kode pengambilan 6 karakter yang unik per hari.
- Pemantauan status pesanan (`MENUNGGU`, `DIPROSES`, `SIAP_DIAMBIL`, `SELESAI`, `DIBATALKAN`) serta riwayat pesanan.
- Pembatalan pesanan oleh pelanggan khusus saat status masih `MENUNGGU`.
- Pengaturan akun: ubah nama, email, nomor HP, foto profil, dan ganti password.
- Push notification otomatis via FCM (target MVP Android; heads-up notification + auto-refresh saat foreground, deep-link ke detail/tiket pesanan saat notifikasi diketuk, pendaftaran/penghapusan device token otomatis saat login/logout).

**Aplikasi Web Barista & Admin (React):**

- Autentikasi staf dengan pemisahan peran `barista` (terikat outlet) dan `admin` (lintas semua outlet), termasuk reset password via OTP email.
- Layar antrean pesanan masuk per outlet (pengelompokan status, urutan FIFO, pencarian kode pengambilan 6 karakter, auto-refresh).
- Pengubahan status pesanan bertahap (`MENUNGGU` → `DIPROSES` → `SIAP_DIAMBIL` → `SELESAI`, serta pembatalan pada `MENUNGGU`).
- Pengelolaan ketersediaan menu (`Tersedia` / `Habis`) per outlet secara cepat.
- Pengelolaan CRUD menu, kategori, outlet, dan akun barista oleh Admin; daftar & detail akun pelanggan bersifat baca saja.
- Riwayat pesanan: Admin semua outlet, Barista hanya outlet sendiri.
- Pengaturan akun semua staf: ubah nama, foto profil, email, nomor HP, dan ganti password.

**Backend REST API (Laravel) & MySQL:**

- Seluruh endpoint API v1 (**40 endpoint**), penegakan aturan bisnis BR-01 s.d. BR-10, transaksi ACID, logging perubahan status, manajemen device token FCM, serta Laravel Seeder (3 outlet, 4 kategori, 12 menu).
- Integrasi email OTP (SMTP) dan Firebase Cloud Messaging (**FCM HTTP v1 API**) lewat queue worker, serta rate limiting berlapis pada endpoint sensitif.

**Mock API & Kontrak OpenAPI 3.0:**

- Spesifikasi OpenAPI dan server mock dengan seed data identik agar tim Flutter & React tidak terblokir menunggu penyelesaian backend.

### 2.2 Di Luar Ruang Lingkup (Out-of-Scope — Fase Berikutnya)

- **Integrasi Payment Gateway Online (QRIS / Virtual Account / E-Wallet):** Untuk menjaga kecepatan rilis MVP, pembayaran dilakukan langsung di outlet saat pengambilan pesanan (_pay at counter_). Modul pembayaran digital disiapkan pada Fase 2 (lihat Bagian 12 untuk konfirmasi stakeholder).
- **WebSocket Full Real-Time & Setup Sertifikat APNs iOS:** Pada MVP, pembaruan antrean Web Barista menggunakan polling 5 detik, sedangkan aplikasi mobile memakai **FCM Push Notification (Android)** ditambah fallback polling berkala (5–10 detik) dan pull-to-refresh. Setup sertifikat APNs iOS penuh dan WebSocket real-time masuk lingkup pasca-MVP (field API `platform` sudah mendukung `android|ios`).
- **Program Loyalitas, Poin, & Kode Promo/Diskon.**
- **Kustomisasi Toping/Gula/Es Kompleks (Modifier Matrix):** Catatan sederhana per pesanan diperbolehkan sebagai teks bebas opsional, namun tanpa harga tambahan per add-on.
- **Estimasi Waktu Tunggu Berbasis AI/ML & Penjadwalan Jam Ambil Masa Depan (Scheduled Pickup):** Pre-order MVP diproses segera dalam jam operasional berjalan (07.00–17.00 WIB).
- **Integrasi Printer Struk Termal / Mesin POS Eksternal & Manajemen Inventori Bahan Baku.**
- **Verifikasi email saat mengganti email, login/registrasi berbasis OTP, dan pengelolaan akun `admin` lain lewat UI** (akun admin dibuat via seeder).
- Push notification untuk status `DIPROSES`, `SELESAI`, atau pembatalan mandiri oleh pelanggan; notifikasi promosi/broadcast; toggle preferensi opt-in/opt-out terpisah di dalam aplikasi (kontrol izin mengikuti pengaturan OS); serta halaman log pengiriman notifikasi di dashboard (kegagalan pengiriman hanya tercatat di `failed_jobs` bawaan Laravel).

## 3. Pengguna, Persona & Matriks Hak Akses (RBAC)

### 3.1 Profil Pengguna

| Peran (`role`)         | Platform                  | Deskripsi Singkat                                                              | Tujuan Utama                                                                                                                                                                                |
| ---------------------- | ------------------------- | ------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Pelanggan (`customer`) | Aplikasi Mobile (Flutter) | Karyawan yang bekerja di salah satu dari 3 gedung perkantoran lokasi KopiKita. | Memesan kopi sebelum turun dari ruang kerja dan langsung mengambil tanpa mengantre lama.                                                                                                    |
| Barista (`barista`)    | Aplikasi Web (React)      | Staf operasional di outlet KopiKita (ditugaskan ke satu `outlet_id` spesifik). | Melihat pesanan masuk secara real-time, memproses pesanan secara berurutan, menyerahkan pesanan sesuai kode 6 karakter, dan menandai menu habis.                                            |
| Admin (`admin`)        | Aplikasi Web (React)      | Pemilik atau manajer operasional KopiKita yang mengawasi 3 outlet.             | Mengelola daftar menu, harga, kategori, outlet, dan akun barista; memantau akun pelanggan; memantau pesanan dan riwayat di seluruh outlet; serta mengelola ketersediaan menu lintas outlet. |

> [!NOTE]
> Jika pemilik menginginkan kesederhanaan ekstra pada tahap pilot, satu akun staf dapat diberi peran `admin` agar dapat merangkap tugas barista sekaligus pengelola menu. Namun secara arsitektur dan keamanan, kode tetap memisahkan role `barista` (terikat `outlet_id`) dan `admin` (akses global 3 outlet).

### 3.2 Matriks Hak Akses (RBAC)

| Kemampuan / Fitur                                                      | Pelanggan (`customer`) | Barista (`barista`)       | Admin (`admin`)             |
| ---------------------------------------------------------------------- | ---------------------- | ------------------------- | --------------------------- |
| Mendaftar & login di aplikasi mobile                                   | Ya                     | Tidak                     | Tidak                       |
| Login ke dashboard web operasional                                     | Tidak                  | Ya                        | Ya                          |
| Melihat daftar outlet aktif & jam buka                                 | Ya                     | Ya                        | Ya                          |
| Melihat katalog 12 menu & status stok                                  | Ya                     | Ya (outlet sendiri)       | Ya (semua outlet)           |
| Membuat pesanan pre-order (maks 5/menu)                                | Ya                     | Tidak                     | Tidak                       |
| Melihat detail & status pesanan sendiri                                | Ya                     | Tidak                     | Tidak                       |
| Membatalkan pesanan sendiri (status `MENUNGGU`)                        | Ya                     | Tidak                     | Tidak                       |
| Melihat antrean pesanan masuk per outlet                               | Tidak                  | Ya (hanya outlet sendiri) | Ya (pilih outlet mana saja) |
| Memajukan status (`MENUNGGU → DIPROSES → SIAP_DIAMBIL → SELESAI`)      | Tidak                  | Ya (hanya outlet sendiri) | Ya                          |
| Membatalkan pesanan pelanggan (status `MENUNGGU`)                      | Tidak                  | Ya (hanya outlet sendiri) | Ya                          |
| Mengubah status ketersediaan menu (`Tersedia`/`Habis`)                 | Tidak                  | Ya (hanya outlet sendiri) | Ya (per outlet mana saja)   |
| Membuat, mengubah harga/detail, & menghapus menu/kategori              | Tidak                  | Tidak                     | Ya                          |
| Mengelola outlet (tambah, ubah, nonaktifkan, hapus)                    | Tidak                  | Tidak                     | Ya                          |
| Mengelola akun barista (tambah, ubah, nonaktifkan, hapus)              | Tidak                  | Tidak                     | Ya                          |
| Melihat daftar & detail akun pelanggan (baca saja)                     | Tidak                  | Tidak                     | Ya                          |
| Melihat riwayat pesanan                                                | Ya (milik sendiri)     | Ya (hanya outlet sendiri) | Ya (semua outlet)           |
| Mengubah profil (nama, foto, email, nomor HP) & ganti password sendiri | Ya                     | Ya                        | Ya                          |
| Reset password via OTP email                                           | Ya                     | Ya                        | Ya                          |
| Mendaftarkan device token & menerima push notification (`SIAP_DIAMBIL` / `DIBATALKAN` oleh staf) | Ya (otomatis)        | Tidak                     | Tidak                       |

## 4. Aturan Bisnis (Business Rules) & Penegakan Teknis

Seluruh aturan bisnis berikut (BR-01 s.d. BR-07 untuk pemesanan, serta BR-08 s.d. BR-10 untuk administrasi data master, keamanan akun, dan notifikasi) **wajib ditegakkan di Backend Laravel & MySQL sebagai Single Source of Truth**. Validasi di Flutter dan React hanya berfungsi sebagai umpan balik UX cepat dan tidak boleh menggantikan validasi server.

### BR-01 — Siklus Status Pesanan & Aturan Pembatalan

- **Definisi:** Setiap pesanan memiliki tepat satu status dari 5 nilai enum: `MENUNGGU` → `DIPROSES` → `SIAP_DIAMBIL` → `SELESAI`, serta status terminal `DIBATALKAN`.
- **Aturan Pembatalan:** Pesanan hanya dapat diubah menjadi `DIBATALKAN` apabila status saat ini masih `MENUNGGU`. Begitu barista memindahkan pesanan ke `DIPROSES`, `SIAP_DIAMBIL`, atau `SELESAI`, permintaan pembatalan dari pelanggan maupun staf wajib ditolak.
- **Penanganan Konkurensi (_Race Condition_):** Apabila pelanggan menekan "Batalkan Pesanan" pada detik yang sama dengan barista menekan "Proses Pesanan", backend wajib membungkus perubahan status dalam transaksi database menggunakan `SELECT ... FOR UPDATE` pada baris `orders`. Siapa yang memperoleh kunci baris terlebih dahulu akan berhasil; permintaan kedua akan membaca status terbaru dan ditolak dengan HTTP `409 Conflict` / `422 Unprocessable Entity`.

### BR-02 — Larangan Lompat atau Mundur Status

**Definisi:** Perubahan status hanya boleh mengikuti urutan maju satu langkah pada grafik transisi yang sah. Status tidak boleh melompat (misalnya `MENUNGGU` langsung ke `SIAP_DIAMBIL` atau `SELESAI`), tidak boleh mundur (misalnya `DIPROSES` kembali ke `MENUNGGU`, atau `SIAP_DIAMBIL` kembali ke `DIPROSES`), dan tidak boleh keluar dari status terminal (`SELESAI` atau `DIBATALKAN`).

```mermaid
stateDiagram-v2
    [*] --> MENUNGGU: Pesanan dibuat saat jam buka
    MENUNGGU --> DIPROSES: Barista mulai memproses
    MENUNGGU --> DIBATALKAN: Dibatalkan saat masih menunggu
    DIPROSES --> SIAP_DIAMBIL: Barista selesai menyiapkan
    SIAP_DIAMBIL --> SELESAI: Diambil dengan kode 6 karakter
    SELESAI --> [*]
    DIBATALKAN --> [*]
```

| Status Awal          | Status Tujuan                    | Diizinkan? | Aktor Berwenang                                      | Kode Error Jika Ditolak                                               |
| -------------------- | -------------------------------- | ---------- | ---------------------------------------------------- | --------------------------------------------------------------------- |
| MENUNGGU             | DIPROSES                         | Ya         | Barista (outlet terkait), Admin                      | —                                                                     |
| MENUNGGU             | DIBATALKAN                       | Ya         | Pelanggan (pemilik), Barista (outlet terkait), Admin | —                                                                     |
| DIPROSES             | SIAP_DIAMBIL                     | Ya         | Barista (outlet terkait), Admin                      | —                                                                     |
| SIAP_DIAMBIL         | SELESAI                          | Ya         | Barista (outlet terkait), Admin                      | —                                                                     |
| MENUNGGU             | SIAP_DIAMBIL / SELESAI           | Tidak      | Tidak ada                                            | `INVALID_STATUS_TRANSITION` (422)                                     |
| DIPROSES             | MENUNGGU / DIBATALKAN / SELESAI  | Tidak      | Tidak ada                                            | `INVALID_STATUS_TRANSITION` (422) / `ORDER_CANNOT_BE_CANCELLED` (422) |
| SIAP_DIAMBIL         | MENUNGGU / DIPROSES / DIBATALKAN | Tidak      | Tidak ada                                            | `INVALID_STATUS_TRANSITION` (422)                                     |
| SELESAI / DIBATALKAN | Status apa pun                   | Tidak      | Tidak ada                                            | `INVALID_STATUS_TRANSITION` (422)                                     |

### BR-03 — Maksimal 5 Porsi per Menu dalam Satu Pesanan

- **Definisi:** Untuk setiap `menu_id` di dalam satu pesanan, jumlah (`quantity`) wajib berada pada rentang `1` sampai `5` (inklusif).
- **Klarifikasi Multi-Menu:** Pelanggan tetap dapat memesan beberapa menu berbeda dalam satu transaksi (misalnya 5 Es Kopi Susu Gula Aren + 5 Butter Croissant = 10 item total), selama masing-masing `menu_id` tidak melebihi 5 porsi.
- **Anti-Bypass Payload Duplikat:** Jika klien mengirimkan array `items` dengan `menu_id` yang sama lebih dari satu kali (misalnya `menu_id: 1, qty: 3` dan `menu_id: 1, qty: 3`), backend wajib menggabungkan/menjumlahkan kuantitas berdasarkan `menu_id` terlebih dahulu sebelum validasi, sehingga total `6` tetap ditolak dengan HTTP `422` (`MAX_QUANTITY_EXCEEDED`).
- **Pengaman Database:** Kolom `order_items.quantity` dilindungi constraint `CHECK (quantity >= 1 AND quantity <= 5)`.

### BR-04 — Menu yang Ditandai "Habis" Tidak Dapat Dipesan

- **Definisi:** Ketersediaan menu dikelola per outlet pada tabel pivot `outlet_menus` (`is_available = true/false`) dan juga memperhatikan status aktif menu global (`menus.is_active = true` dan `deleted_at IS NULL`).
- **Validasi Checkout:** Saat `POST /api/v1/orders` dipanggil, backend memeriksa ketersediaan seluruh `menu_id` pada `outlet_id` tujuan di dalam transaksi database. Jika minimal satu menu berstatus habis (`is_available = false`) atau nonaktif, seluruh pesanan ditolak dengan HTTP `422` (`MENU_UNAVAILABLE`) beserta daftar `menu_id` dan nama menu yang habis agar aplikasi mobile dapat menampilkan pesan jelas.
- **Dampak Terhadap Pesanan Berjalan:** Menandai menu menjadi "Habis" hanya mencegah **pesanan baru**; pesanan yang sudah berstatus `MENUNGGU`, `DIPROSES`, atau `SIAP_DIAMBIL` tidak dibatalkan otomatis (kecuali barista membatalkan secara manual pada status `MENUNGGU` dan menghubungi pelanggan melalui nomor HP yang tercatat pada `users.phone_number`).

### BR-05 — Harga di Pesanan Bersifat Imutabel (Price Snapshot)

- **Definisi:** Harga satuan dan total yang tercatat pada sebuah pesanan tidak boleh berubah meskipun harga master menu di tabel `menus` diubah atau dihapus (soft delete) di kemudian hari.
- **Mekanisme Teknis:**
  - Payload checkout dari klien hanya mengirim `outlet_id`, `pickup_date` (opsional; bila dikirim wajib hari ini), daftar `{ menu_id, quantity }`, dan `customer_note`. Backend dilarang mempercayai harga atau total yang dikirim klien.
  - Backend membaca `menus.base_price` dan `menus.name` terbaru dari database pada saat pembuatan pesanan, lalu menyimpannya sebagai nilai statis ke `order_items.unit_price_snapshot`, `order_items.menu_name_snapshot`, `order_items.subtotal`, dan `orders.total_amount`.
  - Seluruh tampilan riwayat pesanan di Flutter, Web Barista, dan laporan Admin wajib membaca kolom `*_snapshot` dan `orders.total_amount`, bukan melakukan perkalian ulang dengan `menus.base_price`.

### BR-06 — Kode Pengambilan 6 Karakter Unik per Hari

- **Definisi:** Setiap pesanan yang berhasil dibuat mendapatkan satu kode pengambilan (`pickup_code`) sepanjang tepat 6 karakter yang bersifat unik per hari kalender (`pickup_date` dalam zona waktu `Asia/Jakarta`).
- **Spesifikasi Format Karakter:**
  - Panjang: 6 karakter huruf besar dan angka (`CHAR(6)`).
  - Alfabet aman tanpa karakter ambigu (_confusable characters_): `ABCDEFGHJKMNPQRSTUVWXYZ23456789` (31 karakter; mengecualikan `0`, `O`, `1`, `I`, `L` agar pelanggan dan barista tidak salah baca saat transaksi cepat di loket).
  - Jumlah kombinasi per hari: `31^6` = 887.503.681 kombinasi unik/hari.
- **Penjaminan Keunikan:**
  - Di level database, tabel `orders` memiliki composite unique constraint `UNIQUE KEY uq_orders_pickup_date_code (pickup_date, pickup_code)`.
  - Generator kode di Laravel menggunakan `random_int()` dengan retry hingga 100 kali apabila terjadi `Duplicate entry` SQL error (`23000`); bila seluruh percobaan habis, permintaan ditolak `500 PICKUP_CODE_EXHAUSTED`.
  - Kode yang pernah dipakai pada tanggal `2026-11-23` boleh muncul kembali pada `2026-11-24`, namun tidak akan pernah sama dalam tanggal yang sama (lintas seluruh outlet).

### BR-07 — Jam Operasional Outlet (Default 07.00–17.00 WIB)

- **Definisi:** Setiap outlet beroperasi pada rentang `open_time`–`close_time` miliknya. Seed awal memakai 07:00:00–17:00:00 WIB untuk semua outlet, dan Admin dapat mengubahnya lewat CRUD outlet (BR-08). Pembuatan pesanan baru di luar rentang jam outlet tujuan, atau pada outlet dengan `is_active = false`, wajib ditolak.
- **Otoritas Waktu:** Validasi wajib menggunakan jam server (`now('Asia/Jakarta')`), bukan timestamp dari perangkat ponsel pelanggan (mencegah manipulasi jam lokal perangkat).
- **Aturan Batas (Boundary Rules, contoh memakai jam default 07.00–17.00):**
  - `06:59:59` WIB → Ditolak (`OUTLET_CLOSED`, HTTP `422`).
  - `07:00:00` WIB s.d. `17:00:00` WIB → Diterima.
  - `17:00:01` WIB → Ditolak (`OUTLET_CLOSED`, HTTP `422`).
- **Perilaku di Luar Jam Operasional:**
  - Pelanggan tetap dapat membuka aplikasi, melihat katalog menu outlet, melihat riwayat pesanan sebelumnya, serta memantau pesanan yang dibuat sebelum pukul 17.00. Tombol checkout/buat pesanan menampilkan keterangan "Outlet Tutup (Buka 07.00–17.00 WIB)".
  - Barista tetap dapat menyelesaikan pesanan aktif (`MENUNGGU` / `DIPROSES` / `SIAP_DIAMBIL`) yang masuk sebelum pukul 17.00 WIB dan mengatur stok menu untuk hari berikutnya.

### BR-08 — Pengelolaan Data Master (Outlet, User, Kategori) & Integritas Referensial

- **Kewenangan:** Hanya `admin` yang dapat membuat, mengubah, dan menghapus outlet, akun barista, kategori, dan menu. Barista dan pelanggan yang memanggil endpoint tersebut ditolak `403 FORBIDDEN`.
- **Cakupan akun:** Akun `barista` dikelola penuh (CRUD). Akun `customer` hanya dapat dibaca (daftar & detail); upaya ubah/hapus ditolak `403 USER_NOT_MANAGEABLE`. Akun `admin` tidak dikelola lewat API/UI.
- **Soft delete:** Outlet, kategori, dan barista dihapus secara soft delete agar `orders`, `order_status_logs`, dan `menus` historis tetap utuh.
- **Proteksi penghapusan:**
  - Outlet tidak dapat dihapus jika masih memiliki pesanan aktif (`MENUNGGU`/`DIPROSES`/`SIAP_DIAMBIL`) atau staf aktif → `422 OUTLET_IN_USE`.
  - Kategori tidak dapat dihapus jika masih dipakai menu yang belum dihapus → `422 CATEGORY_IN_USE`.
- **Sinkronisasi stok:** Outlet baru otomatis mendapat entri `outlet_menus` (`is_available = true`) untuk semua menu; menu baru otomatis didaftarkan ke semua outlet aktif.
- **Keamanan sesi:** Menonaktifkan, menghapus, memindahkan outlet, atau mengganti password seorang barista mencabut seluruh token Sanctum miliknya.
- **Cakupan riwayat pesanan:** Admin melihat semua outlet; Barista hanya outlet miliknya, dan permintaan outlet lain ditolak `403 OUTLET_MISMATCH`.

### BR-09 — Keamanan Reset Password via OTP Email (Alur 2 Langkah)

- **Alur:** `forgot-password` (kirim OTP ke email) → `reset-password` (OTP + password baru + konfirmasi dalam satu request). Berlaku untuk semua role.
- **OTP:** 6 digit numerik (`random_int`), disimpan ter-hash, berlaku 10 menit, maksimal 5 kali salah (lalu `OTP_ATTEMPTS_EXCEEDED` dan OTP hangus). OTP baru menghanguskan OTP lama (satu OTP aktif per email).
- **Anti-enumerasi akun:** `forgot-password` selalu menjawab `200` dengan pesan yang sama, baik email terdaftar, tidak terdaftar, maupun akun nonaktif. Email OTP hanya dikirim untuk akun terdaftar dan aktif. Klien selalu menampilkan toast yang sama dan berpindah ke layar reset, apa pun emailnya.
- **Urutan validasi `reset-password`:** validasi format password didahulukan (gagal format tidak memakan percobaan OTP); email tanpa OTP aktif → `OTP_INVALID` (seragam, termasuk email tidak terdaftar); lalu cek kedaluwarsa (`OTP_EXPIRED`) dan kecocokan OTP (`OTP_INVALID`; salah ke-5 → `OTP_ATTEMPTS_EXCEEDED`).
- **Rate limit:** `forgot-password` 5/menit per IP dan 1/60 detik + 5/jam per email; `reset-password` 5/menit per IP+email. Pelanggaran → `429 TOO_MANY_REQUESTS` + header `Retry-After`. Kunci limiter berbasis email berlaku tanpa memeriksa keberadaan akun.
- **Dampak sukses:** password diganti, record OTP dihapus, semua token Sanctum user dicabut, dan seluruh `user_device_tokens` milik user tersebut dihapus; klien kembali ke halaman login.
- Ganti password saat login (`PUT /profile/password`) wajib `current_password`, password baru berbeda dari yang lama, dan mencabut token lain selain token aktif.

### BR-10 — Push Notification Otomatis Mobile (FCM HTTP v1 API)

- **Pemicu:** hanya dua transisi status oleh staf (`barista`/`admin`):
  1. `DIPROSES` → `SIAP_DIAMBIL`
  2. `MENUNGGU` → `DIBATALKAN` (khusus pembatalan oleh barista/admin; pembatalan mandiri pelanggan via `POST /orders/{id}/cancel` **tidak** memicu push notification).
  Transisi status lain (`MENUNGGU` → `DIPROSES`, `SIAP_DIAMBIL` → `SELESAI`) tidak mengirim push notification.
- **Non-blocking:** pengiriman memakai queue job (`SendOrderStatusPush`) yang didispatch setelah transaksi commit (`afterCommit`). Kegagalan FCM tidak menggagalkan perubahan status maupun respons API.
- **Idempoten:** transisi `DIPROSES → SIAP_DIAMBIL` dan `MENUNGGU → DIBATALKAN` saling eksklusif dan masing-masing hanya dapat sukses sekali seumur hidup pesanan (state machine BR-02 + `SELECT ... FOR UPDATE`), sehingga job ter-dispatch tepat satu kali per event pada pesanan yang sama. Retry job hanya terjadi pada kegagalan transien. Jendela duplikat sempit (worker crash di antara kirim sukses dan penyelesaian job) diterima sebagai risiko best-effort; `retry_after` queue wajib lebih besar dari timeout job.
- **Best-effort & auto-prune token:** tidak ada tabel/kolom log pengiriman dan tidak ada pesan error ke pelanggan. Pelanggan tetap memiliki fallback polling 5–10 detik di aplikasi. Kegagalan akhir setelah retry habis tercatat otomatis di `failed_jobs` (queue driver `database`, payload memuat `order_id`). Jika FCM mengembalikan error `UNREGISTERED` (HTTP 404) atau token invalid, baris token terkait di `user_device_tokens` langsung dihapus tanpa retry. Jika pelanggan belum memiliki token perangkat aktif, job dilewati dan dicatat di log aplikasi tanpa retry.
- **Retry:** 3 percobaan (backoff 30 detik, 2 menit, 5 menit), timeout HTTP 15 detik, timeout job 30 detik.
- **Target & Keamanan Multi-Device (`user_device_tokens`):** satu akun `customer` dapat mendaftarkan lebih dari satu perangkat (`1:N` via `POST /device-tokens`, platform `android` atau `ios`). Upsert berbasis `token`: apabila token yang sama sudah terdaftar atas `user_id` lain (mis. ganti akun di perangkat yang sama), kepemilikan `user_id` otomatis dipindahkan ke akun aktif agar notifikasi tidak bocor. Saat logout (`DELETE /device-tokens`) atau reset password sukses (`BR-09`), token perangkat terkait dihapus.
- **Payload Notifikasi & Data FCM** (item dibaca dari snapshot BR-05; total diformat pemisah ribuan; `android.priority = HIGH` dengan `channel_id = kopikita_orders`):
  - **`SIAP_DIAMBIL`:**
    - `notification.title`: `Pesanan {pickup_code} Siap Diambil!`
    - `notification.body`: `{outlet_name} · {ringkasan_item} · Total Rp {total_amount} (bayar di kasir)`
    - `data`: `{ "type": "ORDER_READY", "order_id": "{id}", "pickup_code": "{pickup_code}", "status": "SIAP_DIAMBIL", "outlet_name": "{outlet_name}" }`
  - **`DIBATALKAN` (oleh staf):**
    - `notification.title`: `Pesanan {pickup_code} Dibatalkan`
    - `notification.body`: `{outlet_name}: {cancel_reason}`
    - `data`: `{ "type": "ORDER_CANCELLED", "order_id": "{id}", "pickup_code": "{pickup_code}", "status": "DIBATALKAN", "outlet_name": "{outlet_name}", "cancel_reason": "{cancel_reason}" }`

### Prasyarat & Batas Checkout Tambahan (Ditegakkan Server)

Selain BR-01 s.d. BR-10, `POST /api/v1/orders` menolak permintaan yang tidak memenuhi dua prasyarat berikut:

- **Nomor HP wajib (`422 PHONE_NUMBER_REQUIRED`):** akun pelanggan tanpa `users.phone_number` tidak boleh membuat pesanan, karena nomor tersebut dipakai barista untuk menghubungi pelanggan secara langsung jika terjadi kendala stok atau pembatalan pesanan (BR-04). Registrasi (`FR-M01`) dan `PUT /profile` (`FR-M08`) sudah mewajibkan nomor HP, sehingga kondisi ini hanya terpicu oleh data lama/manual.
- **Maksimal 3 pesanan aktif (`422 ACTIVE_ORDER_LIMIT_REACHED`):** pelanggan yang sudah memiliki 3 pesanan berstatus `MENUNGGU`, `DIPROSES`, atau `SIAP_DIAMBIL` harus menyelesaikan atau membatalkannya sebelum membuat pesanan baru. Pemeriksaan dilakukan di dalam transaksi yang sama dengan pembuatan pesanan.

## 5. Alur Pengguna & Kebutuhan Fungsional

### 5.1 Alur End-to-End Pre-Order (Sequence Diagram)

```mermaid
sequenceDiagram
    autonumber
    actor P as Pelanggan (Flutter)
    participant API as Laravel API
    participant DB as MySQL
    actor B as Barista (React Web)
    participant FCM as FCM (Push Notification)
    P->>API: GET /api/v1/outlets/1/menus
    API->>DB: Query menu dan ketersediaan outlet
    DB-->>API: Daftar 12 menu per 4 kategori
    API-->>P: 200 OK (menu beserta status Tersedia atau Habis)
    Note over P: Pilih item (maks 5/menu) dan checkout
    P->>API: POST /api/v1/orders (outlet_id, items)
    API->>API: Validasi jam buka 07.00-17.00 WIB dan batas 5 porsi
    API->>DB: BEGIN TRANSACTION + cek ketersediaan + snapshot harga + generate kode 6 char
    DB-->>API: Simpan orders, order_items, order_status_logs
    API-->>P: 201 Created (status MENUNGGU, kode pickup 6 char)
    loop Auto-refresh polling 5 detik
        B->>API: GET /api/v1/admin/outlets/1/orders
        API-->>B: Daftar antrean pesanan masuk
    end
    B->>API: PATCH /api/v1/admin/outlets/1/orders/{id}/status (DIPROSES)
    API->>DB: SELECT FOR UPDATE + validasi transisi + update DIPROSES
    API-->>B: 200 OK
    B->>API: PATCH /api/v1/admin/outlets/1/orders/{id}/status (SIAP_DIAMBIL)
    API->>DB: SELECT FOR UPDATE + update SIAP_DIAMBIL
    API-->>B: 200 OK
    API--)FCM: Job antrean (afterCommit): kirim push pesanan siap diambil (juga bila DIBATALKAN oleh staf)
    FCM--)P: Push notification ke perangkat pelanggan (tap deep-link ke tiket pesanan)
    P->>API: GET /api/v1/orders/{id} (auto-refresh / fallback polling 5-10 detik)
    API-->>P: Status SIAP_DIAMBIL
    Note over P,B: Pelanggan datang ke outlet dan sebutkan kode 6 karakter
    B->>API: PATCH /api/v1/admin/outlets/1/orders/{id}/status (SELESAI)
    API->>DB: SELECT FOR UPDATE + update SELESAI
    API-->>B: 200 OK
```

### 5.2 Modul A — Aplikasi Mobile Pelanggan (Flutter)

#### `FR-M01` Autentikasi & Profil Pelanggan

Deskripsi: Pelanggan dapat mendaftar akun baru (nama, email kantor/pribadi, nomor HP aktif, kata sandi), masuk, dan keluar dari aplikasi. Token autentikasi disimpan aman (`flutter_secure_storage`).

Kriteria Penerimaan:

- `phone_number` wajib diisi (tervalidasi format nomor HP Indonesia) saat registrasi pelanggan dan tersimpan di profil.
- Registrasi dan login mengembalikan token Bearer dan profil user (`role: customer`).
- Sesi tetap aktif saat aplikasi dibuka kembali hingga token dicabut atau user logout.

#### `FR-M02` Pemilihan Outlet & Indikator Jam Operasional

Deskripsi: Layar beranda menampilkan 3 outlet KopiKita lengkap dengan lokasi gedung, jam buka `07.00–17.00 WIB`, dan badge status `BUKA` / `TUTUP` berdasarkan waktu server (`server_time` dari API).

Kriteria Penerimaan:

- Ketiga outlet tampil dengan jelas beserta opsi mengganti outlet aktif.
- Apabila `is_open = false`, banner informasi jam operasional tampil mencolok di layar menu dan keranjang.

#### `FR-M03` Eksplorasi Katalog Menu per Outlet

Deskripsi: Menampilkan daftar menu pada outlet terpilih yang dikelompokkan/difilter berdasarkan 4 kategori (`Kopi Susu`, `Kopi Klasik`, `Non-Kopi`, `Roti & Camilan`) serta fitur pencarian nama menu.

Kriteria Penerimaan:

- Menu dengan `is_available = false` tampil dengan badge "Habis" (abu-abu/redup) dan tombol "+ Tambah" dinonaktifkan (BR-04).
- Harga tampil dalam format `Rp` (mis. `Rp 22.000`).

#### `FR-M04` Manajemen Keranjang Belanja

Deskripsi: Pelanggan dapat menambahkan item, mengubah kuantitas, dan menambahkan catatan singkat per pesanan (opsional, maks 200 karakter).

Kriteria Penerimaan:

- **Single-Outlet Cart:** Satu keranjang hanya boleh berisi menu dari 1 outlet. Jika pelanggan menambahkan menu dari outlet berbeda saat keranjang belum kosong, muncul dialog konfirmasi "Ganti outlet dan kosongkan keranjang sebelumnya?".
- **Batas 5 Porsi:** Stepper tombol `+` berhenti di angka `5` per menu dengan tooltip/toast "Maksimal 5 porsi per menu dalam satu pesanan" (BR-03).

#### `FR-M05` Pembuatan Pesanan (Checkout) & Kode Pengambilan

Deskripsi: Pelanggan meninjau ringkasan pesanan (outlet, daftar item, harga satuan, total harga), lalu menekan "Buat Pesanan".

Kriteria Penerimaan:

- Setelah sukses (`201 Created`), aplikasi menavigasi ke layar Detail Pesanan Aktif dengan Kode Pengambilan 6 Karakter berukuran besar dan mudah dibaca di konter (mis. `K7P9M2`).
- Jika API menolak karena `OUTLET_CLOSED` atau `MENU_UNAVAILABLE`, pesan error yang spesifik ditampilkan dan keranjang tidak hilang agar pelanggan dapat menyesuaikan item.
- Pesan khusus ditampilkan untuk `PHONE_NUMBER_REQUIRED` (arahkan melengkapi nomor HP di Pengaturan) dan `ACTIVE_ORDER_LIMIT_REACHED` (arahkan menyelesaikan atau membatalkan pesanan aktif lebih dulu).

#### `FR-M06` Pemantauan Status & Riwayat Pesanan

Deskripsi: Pelanggan dapat melihat daftar pesanan aktif serta riwayat pesanan lampau. Layar detail pesanan aktif menampilkan stepper visual 4 tahap (`MENUNGGU` → `DIPROSES` → `SIAP_DIAMBIL` → `SELESAI`) atau status `DIBATALKAN`.

Kriteria Penerimaan:

- Layar detail pesanan aktif melakukan auto-refresh polling setiap 5–10 detik selama status masih `MENUNGGU`, `DIPROSES`, atau `SIAP_DIAMBIL`, dan berhenti polling saat mencapai `SELESAI` atau `DIBATALKAN`.
- Mendukung pull-to-refresh manual.
- Riwayat pesanan lama selalu menampilkan harga snapshot saat transaksi dibuat (BR-05).

#### `FR-M07` Pembatalan Pesanan oleh Pelanggan

Deskripsi: Pelanggan dapat membatalkan pesanan yang belum diproses oleh barista.

Kriteria Penerimaan:

- Tombol "Batalkan Pesanan" hanya muncul/aktif ketika status pesanan adalah `MENUNGGU` (BR-01).
- Memunculkan dialog konfirmasi sebelum memanggil API `POST /orders/{id}/cancel`.
- Jika saat konfirmasi ternyata barista sudah terlanjur mengubah status menjadi `DIPROSES`, aplikasi menampilkan informasi "Pesanan sudah mulai diproses oleh barista dan tidak dapat dibatalkan" dan langsung me-refresh status terbaru.

#### `FR-M08` Pengaturan Akun (Profil, Foto Profil & Ganti Password)

Deskripsi: Layar Pengaturan (dari tab Profil) bagi pelanggan untuk mengelola data akun sendiri.

Kriteria Penerimaan:

- Pelanggan dapat mengubah nama, email, dan nomor HP. `phone_number` tetap wajib berformat nomor HP Indonesia; email harus unik. Helper text di kolom nomor HP: "Nomor ini dipakai barista untuk menghubungi Anda jika ada kendala pesanan".
- Foto profil: pilih dari kamera atau galeri (JPG/PNG/WebP, maks 2 MB), tampilkan pratinjau sebelum unggah, dan sediakan aksi Hapus foto. Bila belum ada foto, tampil avatar inisial nama.
- Ganti password: input password lama, password baru (min 8 karakter), dan konfirmasi. Salah password lama menampilkan error pada kolom tersebut (`CURRENT_PASSWORD_INVALID`).
- Setelah ganti password, sesi di perangkat lain berakhir; sesi perangkat ini tetap aktif.

#### `FR-M09` Lupa Password via OTP Email

Deskripsi: Pelanggan yang lupa password dapat mereset lewat kode OTP yang dikirim ke email.

Kriteria Penerimaan:

- Tautan "Lupa password?" di layar Login membuka alur **2 layar**: (1) input email, (2) input OTP 6 digit + password baru + konfirmasi dalam satu layar.
- Layar 1 selalu menampilkan pesan yang sama ("Jika email terdaftar, kode OTP telah dikirim") dan **selalu** berpindah ke layar 2 tanpa membocorkan apakah email terdaftar (BR-09).
- Layar 2 menampilkan hitung mundur masa berlaku OTP (10 menit) dan tombol Kirim ulang yang aktif setelah 60 detik; kirim ulang **tidak mengosongkan** field password.
- Error `OTP_INVALID`, `OTP_EXPIRED`, `OTP_ATTEMPTS_EXCEEDED` ditampilkan jelas; pada `OTP_ATTEMPTS_EXCEEDED`/`OTP_EXPIRED` pelanggan diarahkan meminta OTP baru di layar yang sama.
- Pada `429 TOO_MANY_REQUESTS`, tombol dinonaktifkan dengan hitung mundur dari `retry_after_seconds`.
- Setelah sukses, pelanggan diarahkan ke layar Login dengan pesan sukses.

#### `FR-M10` Push Notification Status Pesanan (Mobile)

Deskripsi: Saat barista menandai pesanan `SIAP_DIAMBIL` atau membatalkan pesanan `DIBATALKAN`, pelanggan menerima push notification otomatis via FCM di perangkatnya (BR-10). Target MVP adalah Android terlebih dahulu; mekanisme izin mengikuti pengaturan OS tanpa toggle terpisah di aplikasi.

Kriteria Penerimaan:

- Aplikasi meminta izin notifikasi OS setelah pelanggan login (Android 13+ `POST_NOTIFICATIONS` / iOS); jika izin ditolak, aplikasi tetap berfungsi normal dengan fallback polling 5–10 detik (`FR-M06`).
- Aplikasi mendaftarkan FCM token ke backend (`POST /api/v1/device-tokens`) saat login, saat app dibuka kembali dengan sesi aktif, dan saat `onTokenRefresh`, serta menghapusnya (`DELETE /api/v1/device-tokens`) secara best-effort saat logout sebelum menghapus sesi lokal.
- Notifikasi memuat `pickup_code`, nama outlet, ringkasan item/total (saat `SIAP_DIAMBIL`) atau `cancel_reason` (saat `DIBATALKAN` oleh staf), serta payload `data.order_id`.
- Saat aplikasi di **foreground**, notifikasi tetap tampil sebagai heads-up banner (`flutter_local_notifications`, channel `kopikita_orders`) dan memicu refresh status pesanan aktif.
- Mengetuk notifikasi (baik dari foreground, background, maupun terminated) mengarahkan pengguna langsung ke layar Detail/Tiket Pesanan (`order_id` terkait).
- Jika pengiriman gagal di sisi backend atau perangkat offline, status pesanan di aplikasi tetap akurat saat disegarkan dan tidak ada pesan error yang mengganggu pelanggan.

### 5.3 Modul B — Aplikasi Web Barista & Admin (React)

#### `FR-W01` Autentikasi & Ruang Kerja Outlet

Deskripsi: Halaman login web untuk Barista dan Admin.

Kriteria Penerimaan:

- Barista otomatis masuk ke antrean outlet tempatnya ditugaskan dan tidak dapat melihat atau mengubah pesanan outlet lain.
- Admin memiliki outlet switcher di header untuk berpindah antar outlet aktif atau memantau ringkasan.
- Halaman login menyediakan tautan "Lupa password?" (lihat `FR-W11`). Akun `customer` tetap ditolak masuk dashboard web.

#### `FR-W02` Layar Antrean Pesanan Masuk (Order Queue Board)

Deskripsi: Antarmuka utama barista berupa papan antrean 3 kolom aktif (`MENUNGGU`, `DIPROSES`, `SIAP_DIAMBIL`) ditambah tab/laci `Riwayat Hari Ini` (`SELESAI` & `DIBATALKAN`).

Kriteria Penerimaan:

- Setiap kartu pesanan menonjolkan Kode Pengambilan 6 Karakter (font monospace tebal ≥ 24px), waktu masuk pesanan, nama & nomor HP pelanggan (agar barista dapat langsung menghubungi pelanggan saat perlu konfirmasi/pembatalan sesuai BR-04), daftar item beserta jumlah porsi, catatan pelanggan, dan total harga.
- Pesanan dalam status `MENUNGGU` diurutkan berdasarkan waktu masuk tertua lebih dulu (FIFO — _First-In, First-Out_) agar pelanggan yang memesan lebih awal dilayani lebih dulu.
- Kolom pencarian instan (live search) berdasarkan kode pengambilan 6 karakter atau nama pelanggan untuk mempercepat serah terima di loket.
- Auto-refresh setiap 5 detik dengan indikator suara/visual ringan (opsional toggle mute) ketika ada pesanan baru masuk.

#### `FR-W03` Perubahan Status Pesanan Terkunci (State-Locked Actions)

Deskripsi: Tombol aksi pada setiap kartu pesanan hanya menampilkan langkah transisi berikutnya yang sah (BR-02).

Kriteria Penerimaan:

- Kartu `MENUNGGU` menampilkan tombol primer "Mulai Proses" (`→ DIPROSES`) dan tombol sekunder "Batalkan" (`→ DIBATALKAN`, dengan input alasan singkat opsional).
- Kartu `DIPROSES` hanya menampilkan tombol "Tandai Siap Diambil" (`→ SIAP_DIAMBIL`).
- Kartu `SIAP_DIAMBIL` hanya menampilkan tombol "Serahkan & Selesai" (`→ SELESAI`) dengan tampilan pengingat kode pengambilan untuk verifikasi visual barista sebelum menyerahkan minuman.
- Kartu `SELESAI` dan `DIBATALKAN` bersifat read-only tanpa tombol ubah status.

#### `FR-W04` Toggle Cepat Ketersediaan Menu per Outlet

Deskripsi: Halaman/tab "Stok Menu Outlet" bagi Barista dan Admin untuk menandai menu `Tersedia` atau `Habis` dalam 1 klik (BR-04).

Kriteria Penerimaan:

- Menampilkan 12 menu beserta kategorinya dengan switch toggle `Tersedia` / `Habis` untuk outlet aktif.
- Perubahan tersimpan langsung ke API dan langsung tercermin di katalog aplikasi mobile pelanggan.

#### `FR-W05` Manajemen Katalog Menu & Kategori (Khusus Admin)

Deskripsi: Halaman manajemen master menu dan kategori untuk Admin.

Kriteria Penerimaan:

- Admin dapat menambah menu baru, mengedit nama/deskripsi/kategori/harga dasar (`base_price`), mengaktifkan/menonaktifkan menu, dan melakukan soft delete.
- Saat Admin mengubah harga menu, UI menampilkan catatan pengingat: "Perubahan harga hanya berlaku untuk pesanan baru dan tidak mengubah pesanan yang sudah dibuat" (BR-05).
- Ketika menu baru ditambahkan, sistem otomatis membuat entri `outlet_menus` (`is_available = true` secara default) untuk seluruh outlet aktif.

#### `FR-W06` Riwayat Pesanan (Barista & Admin)

Deskripsi: Halaman Riwayat Pesanan untuk menelusuri pesanan lampau. Admin melihat semua outlet; Barista hanya outlet miliknya (BR-08).

Kriteria Penerimaan:

- Tabel berpaginasi (default 15 baris) dengan kolom: kode pengambilan, tanggal ambil, outlet, nama pelanggan, total, status.
- Filter: outlet (dropdown hanya untuk Admin; Barista terkunci ke outletnya), rentang tanggal (`pickup_date`), status (default `SELESAI` + `DIBATALKAN`), serta pencarian kode pengambilan / nama / nomor HP. Default tampilan UI: 7 hari terakhir.
- Klik baris membuka detail: item beserta harga snapshot (BR-05), catatan pelanggan, alasan batal, dan jejak perubahan status (siapa, kapan, dari/ke status).
- Halaman read-only, tanpa tombol ubah status.

#### `FR-W07` Manajemen Outlet (Khusus Admin)

Deskripsi: CRUD outlet dari menu Master Data → Outlet.

Kriteria Penerimaan:

- Daftar outlet (kode, nama, lokasi, jam operasional, status aktif/nonaktif) dengan pencarian dan filter status.
- Form tambah/ubah: `code` (unik), `name`, `location_detail`, `open_time`, `close_time` (harus setelah jam buka), dan toggle `is_active`.
- Catatan UI saat menambah outlet: "Semua menu akan otomatis terdaftar di outlet ini dengan status Tersedia".
- Catatan UI saat menonaktifkan: "Outlet tidak muncul di aplikasi pelanggan dan tidak menerima pesanan baru; pesanan berjalan tetap bisa diselesaikan".
- Hapus meminta konfirmasi; jika `OUTLET_IN_USE`, tampilkan jumlah pesanan aktif dan staf aktif yang menghalangi.

#### `FR-W08` Manajemen User (Khusus Admin)

Deskripsi: Halaman Master Data → Pengguna dengan dua tab: Barista (CRUD penuh) dan Pelanggan (baca saja).

Kriteria Penerimaan:

- Tab Barista: tambah (nama, email, nomor HP opsional, password, outlet), ubah (password opsional, pindah outlet, toggle aktif), dan hapus dengan dialog konfirmasi. Mengubah password/outlet/status aktif memperingatkan bahwa barista akan otomatis keluar dari sesinya.
- Tab Pelanggan: daftar dan panel detail (nama, email, nomor HP, status, tanggal daftar) tanpa tombol tambah/ubah/hapus.
- Filter: role, outlet, status aktif; pencarian nama/email/nomor HP; paginasi.
- Akun Admin tidak tampil di daftar.

#### `FR-W09` Manajemen Kategori (Khusus Admin)

Deskripsi: CRUD kategori dari menu Master Data → Kategori (melengkapi pengelolaan menu pada `FR-W05`).

Kriteria Penerimaan:

- Daftar kategori terurut `sort_order` dengan jumlah menu per kategori.
- Form tambah/ubah: `name`, `slug` (otomatis dari nama bila kosong), `icon`, `sort_order`.
- Hapus meminta konfirmasi; jika `CATEGORY_IN_USE`, tampilkan pesan bahwa menu pada kategori tersebut harus dipindahkan/dihapus lebih dulu.

#### `FR-W10` Pengaturan Akun Staf

Deskripsi: Halaman Pengaturan dari menu avatar di header untuk Barista dan Admin.

Kriteria Penerimaan:

- Ubah nama, email, nomor HP (opsional bagi staf), unggah/hapus foto profil, dan ganti password dengan aturan yang sama seperti `FR-M08`.
- Role dan outlet ditampilkan read-only.
- Foto profil tampil di header dan menu avatar; fallback ke avatar inisial.

#### `FR-W11` Lupa Password Staf

Deskripsi: Alur reset password via OTP email untuk Barista dan Admin, identik dengan `FR-M09` namun pada web.

Kriteria Penerimaan:

- **Dua langkah** (email → OTP + password baru dalam satu layar), pesan generik anti-enumerasi, hitung mundur kirim ulang, dan penanganan `429` seperti `FR-M09`.
- Setelah sukses, staf diarahkan ke halaman login.

## 6. Arsitektur Teknis & Desain Basis Data (MySQL)

### 6.1 Gambaran Arsitektur Sistem

- **Mobile Client (Flutter):** Berkomunikasi melalui HTTPS REST API JSON menggunakan `Authorization: Bearer <token>` (Laravel Sanctum). Mengonsumsi env parameter `API_BASE_URL` untuk berpindah antara Mock API dan Laravel API.
- **Web Client (React):** SPA (Single Page Application) berkomunikasi dengan endpoint `/api/v1/admin/*` dan katalog melalui Laravel Sanctum token, dengan env variable `VITE_API_BASE_URL`.
- **Backend (Laravel API):** Menerapkan pola Controller → FormRequest Validation → Service Layer (Business Rules) → Repository/Eloquent Model. Menggunakan Laravel Sanctum untuk autentikasi token dan Policy/Middleware untuk pembatasan peran (`customer`, `barista`, `admin`) serta isolasi outlet barista.
- **Database (MySQL 8.0+):** Menggunakan engine `InnoDB` untuk jaminan transaksi ACID dan `SELECT ... FOR UPDATE`. Seluruh nominal uang disimpan dalam `INT UNSIGNED` (satuan Rupiah penuh tanpa desimal) guna menghindari galat pembulatan floating-point.
- **Layanan Pendukung:**
  - Queue worker (driver `database`) untuk email OTP dan job push notification agar respons API tidak menunggu layanan eksternal.
  - SMTP untuk email OTP (di lokal/test gunakan `MAIL_MAILER=log`).
  - Firebase Cloud Messaging (**FCM HTTP v1 API**, `POST https://fcm.googleapis.com/v1/projects/{FCM_PROJECT_ID}/messages:send` dengan OAuth2 Bearer token Service Account); konfigurasi `FCM_ENABLED`, `FCM_PROJECT_ID`, `FCM_CREDENTIALS_PATH`, `FCM_BASE_URL`.
  - Disk `public` (`php artisan storage:link`) untuk foto profil dan gambar menu.

### 6.2 Diagram Hubungan Entitas (ERD)

```mermaid
erDiagram
    OUTLETS ||--o{ USERS : "memiliki staf"
    OUTLETS ||--o{ OUTLET_MENUS : "mengatur stok"
    OUTLETS ||--o{ ORDERS : "menerima"
    CATEGORIES ||--o{ MENUS : "mengelompokkan"
    MENUS ||--o{ OUTLET_MENUS : "tersedia di"
    MENUS ||--o{ ORDER_ITEMS : "direferensikan oleh"
    USERS ||--o{ ORDERS : "membuat"
    USERS ||--o{ ORDER_STATUS_LOGS : "mengubah status"
    USERS ||--o{ USER_DEVICE_TOKENS : "mendaftarkan"
    ORDERS ||--|{ ORDER_ITEMS : "terdiri dari"
    ORDERS ||--o{ ORDER_STATUS_LOGS : "mencatat riwayat"
    OUTLETS {
        bigint id PK
        varchar code UK
        varchar name
        varchar location_detail
        time open_time
        time close_time
        boolean is_active
        timestamp deleted_at
    }
    USERS {
        bigint id PK
        varchar name
        varchar email UK
        varchar phone_number
        varchar password_hash
        varchar profile_photo_path
        enum role
        bigint outlet_id FK
        boolean is_active
        timestamp deleted_at
    }
    CATEGORIES {
        bigint id PK
        varchar name
        varchar slug UK
        varchar icon
        int sort_order
        timestamp deleted_at
    }
    MENUS {
        bigint id PK
        bigint category_id FK
        varchar code UK
        varchar name
        text description
        int base_price
        boolean is_active
        timestamp deleted_at
    }
    OUTLET_MENUS {
        bigint id PK
        bigint outlet_id FK
        bigint menu_id FK
        boolean is_available
        timestamp updated_at
    }
    ORDERS {
        bigint id PK
        bigint outlet_id FK
        bigint customer_id FK
        varchar pickup_code
        date pickup_date
        enum status
        int total_amount
        text customer_note
        varchar cancel_reason
        timestamp created_at
    }
    ORDER_ITEMS {
        bigint id PK
        bigint order_id FK
        bigint menu_id FK
        varchar menu_name_snapshot
        int unit_price_snapshot
        tinyint quantity
        int subtotal
    }
    ORDER_STATUS_LOGS {
        bigint id PK
        bigint order_id FK
        varchar from_status
        varchar to_status
        bigint changed_by_user_id FK
        timestamp changed_at
    }
    PASSWORD_RESET_OTPS {
        varchar email PK
        varchar otp_hash
        tinyint attempts
        timestamp expires_at
        timestamp last_sent_at
    }
    USER_DEVICE_TOKENS {
        bigint id PK
        bigint user_id FK
        varchar token UK
        enum platform
        timestamp last_used_at
        timestamp created_at
        timestamp updated_at
    }
```

### 6.3 Spesifikasi Tabel, Constraint & Index Kunci

| Tabel               | Kolom Utama & Constraint Kunci                                                                                                                                                                                                                                                                                                                                   | Index Performa                                                                                                                                    | Tujuan Teknis                                                                                                                                                                                                                               |
| ------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| outlets             | `id`, `code` (UNIQUE), `name`, `location_detail`, `open_time` (`07:00:00`), `close_time` (`17:00:00`), `is_active`, `deleted_at`                                                                                                                                                                                                                                 | PRIMARY KEY (`id`)                                                                                                                                | Menyimpan outlet (seed awal 3) dan jam operasional per outlet (BR-07). Dikelola Admin; _soft delete_ menjaga riwayat pesanan (BR-08).                                                                                                       |
| users               | `id`, `name`, `email` (UNIQUE), `phone_number` (`VARCHAR(20)`, wajib untuk `customer`, `NULLABLE` untuk staf), `password`, `role` (`ENUM('customer','barista','admin')`), `outlet_id` (`NULL` untuk customer/admin, wajib terisi untuk `barista`), `profile_photo_path` (`VARCHAR(255)`, `NULLABLE`), `is_active`, `deleted_at`                                  | INDEX (`role`, `outlet_id`)                                                                                                                       | Memisahkan hak akses pelanggan, barista per outlet, dan admin, serta menyimpan nomor HP pelanggan agar barista dapat menghubungi pelanggan bila terjadi pembatalan pesanan (BR-04).                                                         |
| categories          | `id`, `name`, `slug` (UNIQUE), `icon` (`VARCHAR(100)`, `NULLABLE`), `sort_order`, `deleted_at`                                                                                                                                                                                                                                                                   | INDEX (`sort_order`)                                                                                                                              | Mengelompokkan menu (seed awal 4 kategori); dikelola Admin dengan _soft delete_ (BR-08).                                                                                                                                                    |
| menus               | `id`, `category_id` (FK), `code` (UNIQUE), `name`, `description`, `base_price` (`INT UNSIGNED`), `is_active`, `deleted_at`                                                                                                                                                                                                                                       | INDEX (`category_id`, `is_active`)                                                                                                                | Master katalog menu. Menggunakan `deleted_at` (_soft delete_) agar referensi `order_items` historis tetap utuh.                                                                                                                             |
| outlet_menus        | `id`, `outlet_id` (FK), `menu_id` (FK), `is_available` (`BOOLEAN DEFAULT true`), `UNIQUE KEY uq_outlet_menus (outlet_id, menu_id)`                                                                                                                                                                                                                               | INDEX (`outlet_id`, `is_available`)                                                                                                               | Mengelola status "Habis" secara independen di masing-masing outlet (BR-04).                                                                                                                                                                 |
| orders              | `id`, `outlet_id` (FK), `customer_id` (FK), `pickup_code` (`CHAR(6)`), `pickup_date` (`DATE`), `status` (`ENUM('MENUNGGU','DIPROSES','SIAP_DIAMBIL','SELESAI','DIBATALKAN')`), `total_amount` (`INT UNSIGNED`), `customer_note`, `cancel_reason`, `cancelled_at`, `created_at`, `updated_at`, `UNIQUE KEY uq_orders_pickup_date_code (pickup_date, pickup_code)` | INDEX `idx_orders_outlet_status_created` (`outlet_id`, `status`, `created_at`), INDEX `idx_orders_customer_created` (`customer_id`, `created_at`) | Menjamin kode pengambilan 6 karakter unik per hari (BR-06), mempercepat layar antrean FIFO barista saat jam sibuk, dan mempercepat riwayat pelanggan.                                                                                       |
| order_items         | `id`, `order_id` (FK), `menu_id` (FK), `menu_name_snapshot` (`VARCHAR(120)`), `unit_price_snapshot` (`INT UNSIGNED`), `quantity` (`TINYINT UNSIGNED`), `subtotal` (`INT UNSIGNED`), `CHECK (quantity BETWEEN 1 AND 5)`                                                                                                                                           | INDEX (`order_id`)                                                                                                                                | Menyimpan snapshot harga imutabel (BR-05) serta membatasi maksimal 5 porsi per menu di level skema DB (BR-03).                                                                                                                              |
| order_status_logs   | `id`, `order_id` (FK), `from_status` (`NULLABLE`), `to_status`, `changed_by_user_id` (FK), `changed_at`                                                                                                                                                                                                                                                          | INDEX (`order_id`, `changed_at`)                                                                                                                  | Audit trail lengkap setiap perubahan status dan dasar perhitungan KPI waktu respon barista.                                                                                                                                                 |
| password_reset_otps | `email` (PK, `VARCHAR(150)`), `otp_hash`, `attempts` (`TINYINT UNSIGNED DEFAULT 0`), `expires_at`, `last_sent_at` (`NULLABLE`)                                                                                                                                                                                                                                   | PRIMARY KEY (`email`)                                                                                                                             | Satu OTP aktif per email; permintaan baru meng-upsert baris (OTP lama hangus). OTP ter-hash, berlaku 10 menit, maks 5 percobaan (BR-09). Tanpa FK ke `users`; record dihapus setelah reset sukses; baris kedaluwarsa dibersihkan terjadwal. |
| user_device_tokens  | `id`, `user_id` (FK → `users.id` ON DELETE CASCADE), `token` (`VARCHAR(255)`), `platform` (`ENUM('android','ios')`), `last_used_at` (`TIMESTAMP`), `created_at`, `updated_at`                                                                                                                                                                                 | UNIQUE `uq_user_device_tokens_token` (`token`), INDEX (`user_id`)                                                                                 | Menyimpan FCM device token pelanggan (multi-device `1:N`). Token unik global sehingga ganti akun di perangkat sama otomatis memindahkan `user_id` pemilik token; token `UNREGISTERED` otomatis dihapus (BR-10).                            |

## 7. Spesifikasi Seed Data (3 Outlet, 4 Kategori, 12 Menu)

Data berikut wajib menjadi sumber tunggal (_single fixture_) baik untuk Laravel Database Seeder (`database/seeders/*`) maupun Mock API agar hasil pengembangan frontend, mobile, dan QA 100% konsisten.

### 7.1 Seed Data Outlet (3 Outlet)

| ID  | Kode   | Nama Outlet             | Lokasi Gedung Perkantoran             | Jam Operasional         |
| --- | ------ | ----------------------- | ------------------------------------- | ----------------------- |
| 1   | OUT-01 | KopiKita Sudirman Plaza | Lobby Utara, Gedung Sudirman Plaza    | 07:00:00 – 17:00:00 WIB |
| 2   | OUT-02 | KopiKita Kuningan Tower | Lt. 2 Food Promenade, Menara Kuningan | 07:00:00 – 17:00:00 WIB |
| 3   | OUT-03 | KopiKita SCBD Hub       | Lt. Mezzanine, Gedung SCBD Office Hub | 07:00:00 – 17:00:00 WIB |

### 7.2 Seed Data Kategori (4 Kategori)

| ID  | Slug         | Nama Kategori  | Urutan Tampil |
| --- | ------------ | -------------- | ------------- |
| 1   | kopi-susu    | Kopi Susu      | 1             |
| 2   | kopi-klasik  | Kopi Klasik    | 2             |
| 3   | non-kopi     | Non-Kopi       | 3             |
| 4   | roti-camilan | Roti & Camilan | 4             |

### 7.3 Seed Data Menu (12 Menu — 3 Menu per Kategori)

| ID  | Kode  | Nama Menu                     | Kategori       | Harga Dasar (`base_price`) | Deskripsi Singkat                                                 |
| --- | ----- | ----------------------------- | -------------- | -------------------------- | ----------------------------------------------------------------- |
| 1   | MN-01 | Es Kopi Susu Gula Aren        | Kopi Susu      | Rp 22.000                  | Espresso house blend, susu segar, dan gula aren organik.          |
| 2   | MN-02 | Kopi Susu Pandan              | Kopi Susu      | Rp 24.000                  | Kopi susu creamy dengan sirup ekstrak pandan alami.               |
| 3   | MN-03 | Kopi Susu Hazelnut            | Kopi Susu      | Rp 25.000                  | Perpaduan espresso, susu full cream, dan aroma hazelnut panggang. |
| 4   | MN-04 | Iced Americano                | Kopi Klasik    | Rp 18.000                  | Double shot espresso dengan air dingin yang menyegarkan.          |
| 5   | MN-05 | Hot Cappuccino                | Kopi Klasik    | Rp 23.000                  | Espresso seimbang dengan steamed milk dan microfoam lembut.       |
| 6   | MN-06 | Iced Cafe Latte               | Kopi Klasik    | Rp 24.000                  | Double shot espresso dengan susu segar dingin tanpa pemanis.      |
| 7   | MN-07 | Iced Matcha Latte             | Non-Kopi       | Rp 26.000                  | Bubuk matcha premium Uji dicampur susu segar dingin.              |
| 8   | MN-08 | Dark Chocolate Iced           | Non-Kopi       | Rp 24.000                  | Cokelat hitam pekat disajikan dingin dengan susu creamy.          |
| 9   | MN-09 | Lychee Iced Tea               | Non-Kopi       | Rp 20.000                  | Teh hitam seduh dingin dengan sirup dan buah leci utuh.           |
| 10  | MN-10 | Butter Croissant              | Roti & Camilan | Rp 22.000                  | Pastry renyah berlapis dengan mentega Prancis panggang hangat.    |
| 11  | MN-11 | Chocolate Danish              | Roti & Camilan | Rp 24.000                  | Pastry manis berlapis isi dark chocolate stick.                   |
| 12  | MN-12 | Smoked Beef & Cheese Sandwich | Roti & Camilan | Rp 28.000                  | Roti panggang isi daging asap, keju cheddar, dan saus mayo.       |

### 7.4 Seed Data Tambahan untuk Pengujian & Mock API

- **Ketersediaan Awal (`outlet_menus`):** 36 kombinasi (3 outlet × 12 menu). Untuk langsung memvalidasi UI menu habis (BR-04), set `MN-10` (Butter Croissant) pada `OUT-01` dan `MN-07` (Iced Matcha Latte) pada `OUT-02` ke `is_available = false`.
- **Akun Uji Bawaan:**
  - `customer1@kopikita.test` / `password` (`role: customer`, `phone_number: 081234567890`)
  - `barista.sudirman@kopikita.test` / `password` (`role: barista`, `outlet_id: 1`)
  - `barista.kuningan@kopikita.test` / `password` (`role: barista`, `outlet_id: 2`)
  - `admin@kopikita.test` / `password` (`role: admin`, `outlet_id: null`)
- **Konfigurasi Layanan Eksternal (lokal/test):** `FCM_ENABLED=false` (atau `Http::fake()` pada test) dan `MAIL_MAILER=log` agar OTP terbaca di log tanpa mengirim push notification atau email sungguhan.

## 8. Kontrak API (Laravel REST API) & Strategi Mock API

### 8.1 Konvensi Umum API

- **Base Path:** `/api/v1`
- **Header Standar:** `Accept: application/json`, `Content-Type: application/json`, `Authorization: Bearer <token>` (untuk endpoint terproteksi).
- **Format Envelope Sukses:**

```json
{
  "success": true,
  "message": "Pesanan berhasil dibuat",
  "meta": {
    "server_time": "2026-11-23T08:05:12+07:00"
  },
  "data": {}
}
```

- **Format Envelope Error:**

```json
{
  "success": false,
  "error": {
    "code": "MENU_UNAVAILABLE",
    "message": "Sebagian menu pada pesanan Anda sedang habis di outlet ini.",
    "details": {
      "unavailable_menus": [{ "menu_id": 10, "name": "Butter Croissant" }]
    }
  }
}
```

- **Paginasi:** Endpoint daftar berpaginasi menerima `?page=` dan `?per_page=` (default 15, maks 100) dan menambahkan `meta.pagination` (`current_page`, `per_page`, `total`, `last_page`).
- **Rate limit:** Pelanggaran mengembalikan `429` dengan `error.code = TOO_MANY_REQUESTS`, `details.retry_after_seconds`, dan header `Retry-After`.

### 8.2 Daftar Endpoint MVP (40 Endpoint)

| Grup              | Method & Endpoint                                                    | Peran                | Deskripsi & Aturan Bisnis Terkait                                                                                                                                                                                                      |
| ----------------- | -------------------------------------------------------------------- | -------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Auth              | `POST /api/v1/auth/register`                                         | Publik               | Registrasi akun pelanggan (`customer`), wajib menyertakan `phone_number`.                                                                                                                                                              |
| Auth              | `POST /api/v1/auth/login`                                            | Publik               | Login dan mendapatkan Bearer Token Sanctum + profil user.                                                                                                                                                                              |
| Auth              | `POST /api/v1/auth/logout`                                           | Semua Terautentikasi | Mencabut token sesi aktif.                                                                                                                                                                                                             |
| Auth              | `GET /api/v1/auth/me`                                                | Semua Terautentikasi | Profil user login beserta `server_time`.                                                                                                                                                                                               |
| Katalog           | `GET /api/v1/outlets`                                                | Semua Terautentikasi | Daftar 3 outlet, jam buka, dan flag `is_open_now` (BR-07).                                                                                                                                                                             |
| Katalog           | `GET /api/v1/categories`                                             | Semua Terautentikasi | Daftar 4 kategori menu terurut.                                                                                                                                                                                                        |
| Katalog           | `GET /api/v1/outlets/{outletId}/menus`                               | Semua Terautentikasi | Daftar menu di outlet beserta status `is_available` (BR-04); dukung query `?category_id=` & `?search=`.                                                                                                                                |
| Pesanan (Mobile)  | `POST /api/v1/orders`                                                | customer             | Buat pesanan baru (`outlet_id`, `pickup_date` opsional, `items`, `customer_note`); menegakkan prasyarat nomor HP & maks 3 pesanan aktif serta BR-03 s.d. BR-07.                                                                        |
| Pesanan (Mobile)  | `GET /api/v1/orders`                                                 | customer             | Daftar pesanan milik pelanggan login; filter `?scope=active` atau `?scope=history`.                                                                                                                                                    |
| Pesanan (Mobile)  | `GET /api/v1/orders/{orderId}`                                       | customer             | Detail lengkap pesanan beserta item snapshot & log status.                                                                                                                                                                             |
| Pesanan (Mobile)  | `POST /api/v1/orders/{orderId}/cancel`                               | customer             | Membatalkan pesanan milik sendiri khusus jika status `MENUNGGU` (BR-01).                                                                                                                                                               |
| Operasional (Web) | `GET /api/v1/admin/outlets/{outletId}/orders`                        | barista, admin       | Daftar antrean pesanan outlet beserta informasi kontak pelanggan (`name`, `phone_number`) untuk konfirmasi/pembatalan barista (BR-04); filter `?status=`, `?pickup_code=`, `?date=today`. Barista dibatasi hanya `outlet_id` miliknya. |
| Operasional (Web) | `PATCH /api/v1/admin/outlets/{outletId}/orders/{orderId}/status`     | barista, admin       | Mengubah status ke langkah berikutnya atau `DIBATALKAN` dari `MENUNGGU` (BR-01, BR-02).                                                                                                                                                |
| Operasional (Web) | `PATCH /api/v1/admin/outlets/{outletId}/menus/{menuId}/availability` | barista, admin       | Toggle `is_available` (`true`/`false`) pada outlet tertentu (BR-04).                                                                                                                                                                   |
| Master Menu (Web) | `POST /api/v1/admin/menus`                                           | admin                | Tambah menu baru dan inisialisasi `outlet_menus` di 3 outlet.                                                                                                                                                                          |
| Master Menu (Web) | `PUT /api/v1/admin/menus/{menuId}`                                   | admin                | Ubah detail/harga menu (tidak mengubah `order_items` yang sudah ada, BR-05).                                                                                                                                                           |
| Master Menu (Web) | `DELETE /api/v1/admin/menus/{menuId}`                                | admin                | Soft delete menu dari katalog pemesanan baru.                                                                                                                                                                                          |
| Auth (Reset)      | `POST /api/v1/auth/forgot-password`                                  | Publik               | Kirim OTP 6 digit ke email; respons selalu sama (BR-09).                                                                                                                                                                               |
| Auth (Reset)      | `POST /api/v1/auth/reset-password`                                   | Publik               | Set password baru dengan OTP (`email`, `otp`, `password`, `password_confirmation`); semua token dicabut (BR-09).                                                                                                                       |
| Pengaturan        | `PUT /api/v1/profile`                                                | Semua Terautentikasi | Ubah nama, email, nomor HP (wajib untuk `customer`).                                                                                                                                                                                   |
| Pengaturan        | `POST /api/v1/profile/photo`                                         | Semua Terautentikasi | Unggah/ganti foto profil (`multipart/form-data`, maks 2 MB).                                                                                                                                                                           |
| Pengaturan        | `DELETE /api/v1/profile/photo`                                       | Semua Terautentikasi | Hapus foto profil.                                                                                                                                                                                                                     |
| Pengaturan        | `PUT /api/v1/profile/password`                                       | Semua Terautentikasi | Ganti password (`current_password` wajib); token lain dicabut.                                                                                                                                                                         |
| Riwayat (Web)     | `GET /api/v1/admin/orders/history`                                   | barista, admin       | Riwayat pesanan berpaginasi; filter `outlet_id`, `status`, `date_from`, `date_to`, `search`. Barista dikunci ke outletnya (BR-08).                                                                                                     |
| Riwayat (Web)     | `GET /api/v1/admin/orders/{orderId}`                                 | barista, admin       | Detail pesanan + jejak `status_logs`; barista hanya outlet sendiri.                                                                                                                                                                    |
| Outlet (Web)      | `GET /api/v1/admin/outlets`                                          | admin                | Daftar semua outlet (termasuk nonaktif), berpaginasi.                                                                                                                                                                                  |
| Outlet (Web)      | `GET /api/v1/admin/outlets/{outletId}`                               | admin                | Detail outlet.                                                                                                                                                                                                                         |
| Outlet (Web)      | `POST /api/v1/admin/outlets`                                         | admin                | Tambah outlet; inisialisasi `outlet_menus` untuk semua menu (BR-08).                                                                                                                                                                   |
| Outlet (Web)      | `PUT /api/v1/admin/outlets/{outletId}`                               | admin                | Ubah data/jam operasional/status aktif outlet.                                                                                                                                                                                         |
| Outlet (Web)      | `DELETE /api/v1/admin/outlets/{outletId}`                            | admin                | Soft delete; ditolak `OUTLET_IN_USE` bila ada pesanan/staf aktif.                                                                                                                                                                      |
| User (Web)        | `GET /api/v1/admin/users`                                            | admin                | Daftar `barista` dan `customer` (baca saja), berpaginasi; filter `role`, `outlet_id`, `is_active`, `search`.                                                                                                                           |
| User (Web)        | `GET /api/v1/admin/users/{userId}`                                   | admin                | Detail barista/customer.                                                                                                                                                                                                               |
| User (Web)        | `POST /api/v1/admin/users`                                           | admin                | Buat akun `barista` (wajib `outlet_id`).                                                                                                                                                                                               |
| User (Web)        | `PUT /api/v1/admin/users/{userId}`                                   | admin                | Ubah barista; customer → `403 USER_NOT_MANAGEABLE`.                                                                                                                                                                                    |
| User (Web)        | `DELETE /api/v1/admin/users/{userId}`                                | admin                | Soft delete barista + cabut token; customer → `403 USER_NOT_MANAGEABLE`.                                                                                                                                                               |
| Kategori (Web)    | `POST /api/v1/admin/categories`                                      | admin                | Tambah kategori (`name`, `slug`, `icon`, `sort_order`).                                                                                                                                                                                |
| Kategori (Web)      | `PUT /api/v1/admin/categories/{categoryId}`                          | admin                | Ubah kategori.                                                                                                                                                                                                                         |
| Kategori (Web)      | `DELETE /api/v1/admin/categories/{categoryId}`                       | admin                | Soft delete; ditolak `CATEGORY_IN_USE` bila masih dipakai menu.                                                                                                                                                                        |
| Notifikasi (Mobile) | `POST /api/v1/device-tokens`                                         | customer             | Mendaftarkan atau memperbarui (`upsert`) FCM device token (`token`, `platform: android\|ios`); otomatis memindahkan kepemilikan bila token sebelumnya milik akun lain di perangkat sama (BR-10).                                     |
| Notifikasi (Mobile) | `DELETE /api/v1/device-tokens`                                       | customer             | Menghapus FCM device token milik akun login saat logout (`token`); bersifat idempoten (BR-10).                                                                                                                                         |

### 8.3 Contoh Payload Buat Pesanan (`POST /api/v1/orders`)

Request:

```json
{
  "outlet_id": 1,
  "customer_note": "Es sedikit saja untuk kopi susu",
  "items": [
    { "menu_id": 1, "quantity": 2 },
    { "menu_id": 12, "quantity": 1 }
  ]
}
```

Catatan payload: `pickup_date` opsional (default = sekarang, zona `Asia/Jakarta`); nilai selain hari ini ditolak `422 PICKUP_DATE_INVALID`. Prasyarat: akun wajib memiliki `phone_number` (`422 PHONE_NUMBER_REQUIRED`) dan maksimal 3 pesanan aktif (`422 ACTIVE_ORDER_LIMIT_REACHED`).

Response `201 Created`:

```json
{
  "success": true,
  "message": "Pesanan berhasil dibuat",
  "meta": {
    "server_time": "2026-11-23T08:05:12+07:00"
  },
  "data": {
    "id": 104,
    "outlet": { "id": 1, "code": "OUT-01", "name": "KopiKita Sudirman Plaza" },
    "pickup_code": "K7P9M2",
    "pickup_date": "2026-11-23",
    "status": "MENUNGGU",
    "total_amount": 72000,
    "customer_note": "Es sedikit saja untuk kopi susu",
    "created_at": "2026-11-23T08:05:12+07:00",
    "items": [
      {
        "menu_id": 1,
        "menu_name_snapshot": "Es Kopi Susu Gula Aren",
        "unit_price_snapshot": 22000,
        "quantity": 2,
        "subtotal": 44000
      },
      {
        "menu_id": 12,
        "menu_name_snapshot": "Smoked Beef & Cheese Sandwich",
        "unit_price_snapshot": 28000,
        "quantity": 1,
        "subtotal": 28000
      }
    ]
  }
}
```

### 8.4 Kamus Kode Error Bisnis

| Kode Error (`error.code`)     | HTTP Status | Kondisi Pemicu                                                                                                         |
| ----------------------------- | ----------- | ---------------------------------------------------------------------------------------------------------------------- |
| OUTLET_CLOSED                 | 422         | Pembuatan pesanan dilakukan di luar pukul `07:00:00`–`17:00:00` WIB (BR-07).                                           |
| MENU_UNAVAILABLE              | 422         | Satu atau lebih menu pada keranjang berstatus habis (`is_available = false`) atau nonaktif di outlet tersebut (BR-04). |
| MAX_QUANTITY_EXCEEDED         | 422         | Kuantitas untuk salah satu `menu_id` (setelah agregasi duplikat) `< 1` atau `> 5` porsi (BR-03).                       |
| PHONE_NUMBER_REQUIRED         | 422         | Pelanggan membuat pesanan tanpa `phone_number` pada profilnya.                                                          |
| ACTIVE_ORDER_LIMIT_REACHED    | 422         | Pelanggan sudah memiliki 3 pesanan aktif (`MENUNGGU`/`DIPROSES`/`SIAP_DIAMBIL`).                                        |
| PICKUP_DATE_INVALID           | 422         | `pickup_date` yang dikirim bukan tanggal hari ini (WIB) (BR-06).                                                        |
| INVALID_STATUS_TRANSITION     | 422         | Percobaan melompat status, mundur status, atau mengubah pesanan yang sudah `SELESAI`/`DIBATALKAN` (BR-02).             |
| ORDER_CANNOT_BE_CANCELLED     | 422 / 409   | Percobaan membatalkan pesanan ketika status sudah berada di `DIPROSES`, `SIAP_DIAMBIL`, atau `SELESAI` (BR-01).        |
| OUTLET_MISMATCH               | 403         | Barista mencoba mengakses antrean, status pesanan, atau stok menu milik outlet selain `outlet_id` miliknya.            |
| PICKUP_CODE_EXHAUSTED         | 500         | Kegagalan menghasilkan kode unik 6 karakter setelah batas percobaan ulang habis (BR-06).                               |
| TOO_MANY_REQUESTS             | 429         | Melewati rate limit login, OTP, reset/ganti password, atau unggah foto (BR-09).                                        |
| OTP_INVALID                   | 422         | OTP salah atau tidak ada OTP aktif untuk email tersebut (BR-09).                                                       |
| OTP_EXPIRED                   | 422         | OTP lewat 10 menit (BR-09).                                                                                            |
| OTP_ATTEMPTS_EXCEEDED         | 422         | OTP salah 5 kali; OTP dihanguskan (BR-09).                                                                             |
| CURRENT_PASSWORD_INVALID      | 422         | Password lama salah saat ganti password.                                                                               |
| USER_NOT_MANAGEABLE           | 403         | Admin mencoba mengubah/menghapus akun `customer` (BR-08).                                                              |
| OUTLET_IN_USE                 | 422         | Hapus outlet yang masih punya pesanan aktif atau staf aktif (BR-08).                                                   |
| CATEGORY_IN_USE               | 422         | Hapus kategori yang masih dipakai menu (BR-08).                                                                        |

### 8.5 Strategi Mock API untuk Pengembangan Paralel (Mobile & Web)

Agar tim Flutter dan React dapat langsung membangun UI, state management, dan alur transaksi sejak hari pertama tanpa menunggu Laravel API selesai:

1. **Kontrak Tunggal (Contract-First):** Tim Backend dan Frontend menyepakati file spesifikasi `openapi.yaml` (OpenAPI 3.0) pada Fase 0 sebelum penulisan kode fitur dimulai.
2. **Server Mock Berbasis Kontrak + State Sederhana:** Opsi yang disarankan: Gunakan **Stoplight Prism** (`prism mock openapi.yaml`) untuk validasi skema otomatis, ATAU server mock lokal ringan (mis. **JSON Server / Node Express / Mockoon**) yang memuat persis **3 outlet, 4 kategori, dan 12 menu** pada Bagian 7 serta mendukung _in-memory state_ untuk simulasi transisi `MENUNGGU` → `DIPROSES` → `SIAP_DIAMBIL` → `SELESAI`.
3. **Simulasi Kasus Error Aturan Bisnis pada Mock API:**
   - Sediakan header atau query parameter pemicu di Mock API agar tim Flutter & React bisa menguji tampilan error secara penuh:
     - Header `X-Mock-Scenario: OUTLET_CLOSED` → mengembalikan `422 OUTLET_CLOSED`.
     - Header `X-Mock-Scenario: MENU_UNAVAILABLE` → mengembalikan `422 MENU_UNAVAILABLE` (contoh `Butter Croissant`).
     - Header `X-Mock-Scenario: ORDER_CANNOT_BE_CANCELLED` → mengembalikan `422 ORDER_CANNOT_BE_CANCELLED`.
     - Header `X-Mock-Scenario: OTP_INVALID` → `422 OTP_INVALID` pada `reset-password`; `X-Mock-Scenario: TOO_MANY_REQUESTS` → `429 TOO_MANY_REQUESTS` beserta `Retry-After`.
4. **Transisi Mulus ke Laravel API:**
   - Flutter mengambil base URL dari `--dart-define=API_BASE_URL=http://localhost:4010/api/v1` (mock) dan tinggal mengubahnya ke endpoint Laravel staging/produksi tanpa mengubah kode parsing model.
   - React mengambil base URL dari `VITE_API_BASE_URL`.

## 9. Kebutuhan Non-Fungsional (NFR)

### 9.1 Performa & Skalabilitas Jam Sibuk (08.00 & 12.00 WIB)

- **Target Beban:** Mampu melayani 100–300 pengguna aktif bersamaan (_concurrent users_) di jam puncak di 3 outlet tanpa degradasi layanan.
- **Target Latensi API (p95):**
  - Endpoint baca (`GET /menus`, `GET /orders`, `GET /admin/.../orders`): **< 300 ms**.
  - Endpoint tulis (`POST /orders`, `PATCH .../status`): **< 500 ms**.
- **Optimasi:** Seluruh query papan antrean barista menggunakan index komposit `(outlet_id, status, created_at)` dan tidak melakukan N+1 query (wajib eager loading `items` dan `customer`).

### 9.2 Integritas Data & Reliabilitas

- **Server-Authoritative Time:** Server aplikasi & database wajib tersinkronisasi NTP dan dikunci pada zona waktu `Asia/Jakarta` agar penentuan jam buka `07.00–17.00` dan `pickup_date` selalu akurat.
- **Atomisitas Transaksi:** Pembuatan pesanan (`orders` + `order_items` + `order_status_logs`) serta perubahan status wajib berjalan di dalam `DB::transaction()` MySQL.
- **Isolasi Layanan Eksternal:** Email OTP dan FCM Push Notification berjalan asinkron lewat queue (retry + backoff); kegagalan FCM atau SMTP tidak boleh menggagalkan transaksi pesanan maupun perubahan status (BR-10).

### 9.3 Keamanan & Kontrol Akses

- Seluruh komunikasi produksi wajib menggunakan HTTPS/TLS.
- Kata sandi di-hash menggunakan `bcrypt` / `Argon2id` (bawaan Laravel).
- **Perlindungan IDOR (Insecure Direct Object Reference):**
  - Pelanggan hanya dapat melihat dan membatalkan pesanan dengan `orders.customer_id === auth()->id()`.
  - Barista hanya dapat melihat/mengubah pesanan dan stok dengan `outlet_id === auth()->user()->outlet_id`.
- **Rate Limiting:** Endpoint login dibatasi maks 10 percobaan/menit per IP+email; endpoint `POST /orders` dibatasi untuk mencegah spam bot. Endpoint OTP/reset/ganti password/unggah foto memiliki batas tersendiri (lihat BR-09 dan `API_SPECS.md`).
- **Keamanan OTP & Sesi:** OTP disimpan ter-hash, berumur 10 menit, maksimal 5 percobaan, dan sekali pakai; respons `forgot-password` anti-enumerasi akun; reset/ganti password dan perubahan status/outlet barista mencabut token terkait (BR-08, BR-09).
- **Keamanan Unggah File:** Foto profil divalidasi tipe MIME dan ukuran (JPG/PNG/WebP, maks 2 MB, dimensi maks 4000×4000), nama file diacak, dan hanya disimpan di disk `public` tanpa eksekusi skrip.
- **Rahasia & Data Pribadi:** File kredensial Service Account Firebase (`FCM_CREDENTIALS_PATH`) dan kredensial SMTP hanya di environment/server, tidak pernah di-commit ke repository. Kepemilikan `user_device_tokens` otomatis dipindahkan saat ganti akun di perangkat sama dan dibersihkan saat logout maupun reset password agar notifikasi pesanan tidak bocor ke akun lain.

### 9.4 Usability & Kesiapan Operasional Lapangan

- **Mobile Pelanggan:** Pelanggan reguler dapat mengulang pilihan outlet terakhir dan menyelesaikan pembuatan pesanan dalam ≤ 4 ketukan dari layar menu hingga checkout.
- **Web Barista:** Layar didesain untuk resolusi tablet landscape (≥ 1024px) maupun desktop monitor di area kasir/bar. Kode pengambilan 6 karakter ditampilkan besar dengan font monospace berjarak agar huruf/angka langsung terbaca dari jarak pandang 1 meter.

## 10. Matriks Skenario Uji Aturan Bisnis (QA Acceptance Matrix)

Seluruh skenario berikut wajib diimplementasikan sebagai _Automated Feature Tests_ (PHPUnit / Pest) di Laravel dan diverifikasi ulang saat integrasi E2E Flutter & React.

| ID Uji | Aturan | Skenario Pengujian                                                                                               | Hasil yang Diharapkan                                                                                                                                              |
| ------ | ------ | ---------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| QA-01  | BR-01  | Pelanggan membatalkan pesanan yang masih berstatus `MENUNGGU`.                                                   | Status berubah menjadi `DIBATALKAN` (`200 OK`); log tersimpan.                                                                                                     |
| QA-02  | BR-01  | Pelanggan mencoba membatalkan pesanan yang sudah `DIPROSES`, `SIAP_DIAMBIL`, atau `SELESAI`.                     | Ditolak (`422 ORDER_CANNOT_BE_CANCELLED`); status tidak berubah.                                                                                                   |
| QA-03  | BR-01  | Race condition: pelanggan batalkan dan barista proses pesanan yang sama secara bersamaan.                        | Satu transaksi sukses; transaksi kedua ditolak aman tanpa inkonsistensi status.                                                                                    |
| QA-04  | BR-02  | Barista memajukan status `MENUNGGU` → `DIPROSES` → `SIAP_DIAMBIL` → `SELESAI` secara bertahap.                   | Semua tahap sukses (`200 OK`) dan tercatat urut di `order_status_logs`.                                                                                            |
| QA-05  | BR-02  | Barista mencoba melompat `MENUNGGU` → `SIAP_DIAMBIL` atau `MENUNGGU` → `SELESAI`.                                | Ditolak (`422 INVALID_STATUS_TRANSITION`).                                                                                                                         |
| QA-06  | BR-02  | Barista mencoba memundurkan status `SIAP_DIAMBIL` → `DIPROSES` atau `DIPROSES` → `MENUNGGU`.                     | Ditolak (`422 INVALID_STATUS_TRANSITION`).                                                                                                                         |
| QA-07  | BR-02  | Percobaan mengubah status pesanan yang sudah `SELESAI` atau `DIBATALKAN`.                                        | Ditolak (`422 INVALID_STATUS_TRANSITION`).                                                                                                                         |
| QA-08  | BR-03  | Checkout dengan 1 menu sebanyak `5` porsi dan menu lain sebanyak `5` porsi.                                      | Pesanan berhasil dibuat (`201 Created`).                                                                                                                           |
| QA-09  | BR-03  | Checkout dengan `0` porsi, `6` porsi, atau 2 baris duplikat `menu_id` yang sama (`3 + 3 = 6`).                   | Ditolak (`422 MAX_QUANTITY_EXCEEDED`).                                                                                                                             |
| QA-10  | BR-04  | Barista OUT-01 menandai `Butter Croissant` habis; pelanggan memesan menu itu di OUT-01 vs di OUT-02.             | Checkout di OUT-01 ditolak (`422 MENU_UNAVAILABLE`); checkout di OUT-02 tetap **berhasil**.                                                                        |
| QA-11  | BR-05  | Pelanggan memesan `Es Kopi Susu Gula Aren` (Rp 22.000), lalu Admin mengubah harga menu menjadi Rp 26.000.        | Detail pesanan lama tetap menampilkan `unit_price_snapshot = 22000` dan total tetap; pesanan baru memakai Rp 26.000.                                               |
| QA-12  | BR-06  | Membuat banyak pesanan di hari yang sama vs hari berbeda.                                                        | Semua kode panjangnya 6 karakter bebas huruf ambigu, unik dalam `pickup_date` yang sama; boleh sama di tanggal berbeda.                                            |
| QA-13  | BR-07  | Simulasi jam server pada `06:59:59`, `07:00:00`, `17:00:00`, dan `17:00:01` WIB saat `POST /orders`.             | `06:59:59` & `17:00:01` ditolak (`422 OUTLET_CLOSED`); `07:00:00` & `17:00:00` diterima (`201 Created`).                                                           |
| QA-14  | RBAC   | Barista OUT-01 mencoba mengakses atau mengubah status pesanan milik OUT-02.                                      | Ditolak (`403 OUTLET_MISMATCH`).                                                                                                                                   |
| QA-15  | BR-08  | Admin membuat outlet baru.                                                                                       | `201 Created`; `outlet_menus` terbentuk untuk semua menu dengan `is_available = true`.                                                                             |
| QA-16  | BR-08  | Admin menghapus outlet yang masih punya pesanan aktif atau barista aktif.                                        | Ditolak (`422 OUTLET_IN_USE`) dengan `details.active_orders`/`active_staff`; setelah kosong, hapus berhasil (_soft delete_).                                       |
| QA-17  | BR-08  | Barista atau customer memanggil endpoint CRUD outlet, user, atau kategori.                                       | Ditolak (`403 FORBIDDEN`).                                                                                                                                         |
| QA-18  | BR-08  | Admin membuat barista tanpa `outlet_id`, atau mencoba `PUT`/`DELETE` akun customer.                              | Tanpa `outlet_id` → `422 VALIDATION_ERROR`; ubah/hapus customer → `403 USER_NOT_MANAGEABLE`; daftar customer tetap bisa dibaca.                                    |
| QA-19  | BR-08  | Admin menonaktifkan, memindahkan outlet, atau menghapus barista yang sedang login.                               | Token barista dicabut (request berikutnya `401 UNAUTHENTICATED`); akun nonaktif tidak bisa login (`403 ACCOUNT_INACTIVE`).                                         |
| QA-20  | BR-08  | Admin menghapus kategori yang masih punya menu aktif, lalu kategori kosong.                                      | Pertama `422 CATEGORY_IN_USE`; kedua berhasil (_soft delete_) dan hilang dari `GET /categories`.                                                                   |
| QA-21  | BR-08  | Barista OUT-01 memanggil riwayat tanpa `outlet_id`, lalu dengan `outlet_id=2`; Admin memanggil tanpa filter.     | Barista tanpa filter hanya melihat OUT-01; dengan `outlet_id=2` → `403 OUTLET_MISMATCH`; Admin melihat semua outlet.                                               |
| QA-22  | Akun   | Ganti password dengan `current_password` salah, lalu benar.                                                      | Salah → `422 CURRENT_PASSWORD_INVALID`; benar → `200`, token lain dicabut, token aktif tetap valid.                                                                |
| QA-23  | Akun   | Ubah email ke email milik user lain; customer mengosongkan `phone_number`; unggah foto `> 2 MB` atau non-gambar. | Semua ditolak `422 VALIDATION_ERROR`; unggah foto valid → `profile_photo_url` terisi dan file lama terhapus.                                                       |
| QA-24  | BR-09  | `forgot-password` untuk email terdaftar, tidak terdaftar, dan akun nonaktif.                                     | Respons `200` identik untuk ketiganya; email OTP hanya terkirim untuk akun terdaftar dan aktif.                                                                    |
| QA-25  | BR-09  | OTP benar sebelum 10 menit (dengan password baru valid); OTP salah 5 kali; OTP setelah 10 menit.                 | Benar → `200`, password diganti; salah 5× → `OTP_ATTEMPTS_EXCEEDED` dan OTP hangus; lewat waktu → `OTP_EXPIRED`.                                                   |
| QA-26  | BR-09  | Kirim `forgot-password` lebih dari batas (mis. permintaan ke-2 untuk email sama dalam 60 detik).                 | `429 TOO_MANY_REQUESTS` dengan `Retry-After`; berlaku juga untuk `reset-password`.                                                                                 |
| QA-27  | BR-09  | Reset password berhasil, lalu OTP yang sama dipakai lagi; login dengan password lama.                            | Pemakaian ulang → `OTP_INVALID`; password lama gagal; semua token lama dicabut.                                                                                    |
| QA-28  | BR-10  | `POST /device-tokens` daftar/upsert (termasuk ganti akun di perangkat sama), `DELETE /device-tokens` idempoten, role non-customer, dan `reset-password` pada akun bertoken. | Token tersimpan/di-reassign ke user terbaru; `DELETE` menghapus milik user aktif dan tetap `200` bila diulang; non-customer ditolak `403 FORBIDDEN`; `reset-password` membersihkan seluruh `user_device_tokens` milik user. |
| QA-29  | BR-10  | Barista menandai `DIPROSES → SIAP_DIAMBIL` atau membatalkan `MENUNGGU → DIBATALKAN` untuk pelanggan dengan token perangkat aktif (FCM di-fake).                              | Tepat satu panggilan FCM HTTP v1 per token aktif dengan `notification.title`, `notification.body` (item snapshot / `cancel_reason`), dan `data.order_id`.                                                               |
| QA-30  | BR-10  | FCM membalas `UNREGISTERED` (404), FCM membalas error transien `500`/timeout, atau pelanggan tidak memiliki device token.                                                    | `UNREGISTERED` langsung menghapus baris token tanpa retry; error transien tetap sukses (`200`), maks 3 retry lalu masuk `failed_jobs` tanpa error ke pelanggan; tanpa token dilewati tanpa retry.                      |
| QA-31  | BR-10  | Transisi `MENUNGGU → DIPROSES`, `SIAP_DIAMBIL → SELESAI`, serta pembatalan mandiri oleh pelanggan (`POST /orders/{id}/cancel`).                                              | Tidak ada panggilan ke FCM.                                                                                                                                                                                             |

## 11. Peta Jalan Rilis & Mitigasi Risiko

### 11.1 Tahapan Pelaksanaan

| Fase                              | Fokus Pekerjaan                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             | Deliverable Utama                                                         |
| --------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------- |
| **Fase 0 — Fondasi & Kontrak**    | Finalisasi skema DB, kontrak `openapi.yaml`, fixture seed data, dan Mock API.                                                                                                                                                                                                                                                                                                                                                                                                                               | Dokumen OpenAPI, server Mock API aktif untuk tim Flutter & React.         |
| **Fase 1 — Pengembangan Paralel** | • **Backend:** Migrasi MySQL, Seeder (3 outlet, 4 kategori, 12 menu), API v1 (**40 endpoint**), email OTP, integrasi FCM HTTP v1 API, Feature Tests 10 aturan bisnis (QA-01 s.d. QA-31).<br>• **Mobile (Flutter):** Katalog, keranjang, checkout, kode pengambilan, pantau & batal, pengaturan akun, lupa password OTP, integrasi FCM push notification (Android).<br>• **Web (React):** Antrean FIFO barista, state-locked buttons, toggle stok, riwayat pesanan, CRUD menu/kategori/outlet/user Admin, pengaturan akun, lupa password OTP. | Aplikasi terhubung ke Mock API & seluruh unit/feature test backend hijau. |
| **Fase 2 — Integrasi & Pilot**    | Penyambungan Flutter & React ke Laravel Staging, uji kirim email OTP dan push notification FCM dengan perangkat Android nyata, uji beban simulasi jam 08.00/12.00, UAT di 1 outlet pilot (`OUT-01`), lalu rollout penuh ke `OUT-02` & `OUT-03`.                                                                                                                                                                                                                                                                | Aplikasi siap produksi di 3 outlet tanpa bug kritikal aturan bisnis.      |
| **Fase 3 — Pasca-MVP**            | Evaluasi adopsi 30 hari pertama dan prioritas fitur lanjutan (pembayaran QRIS, WebSocket real-time, dukungan penuh APNs iOS, promo).                                                                                                                                                                                                                                                                                                                                                                         | Backlog Fase 2 berdasarkan metrik nyata lapangan.                         |

### 11.2 Daftar Risiko & Rencana Mitigasi

| Risiko                                                          | Dampak                                                                   | Mitigasi                                                                                                                                                                                                                   |
| --------------------------------------------------------------- | ------------------------------------------------------------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Lonjakan pre-order serentak pada 07.55–08.05                    | Barista tetap kewalahan memproses puluhan pesanan masuk bersamaan.       | Urutkan antrean secara FIFO yang jelas, batasi 5 porsi/menu (BR-03), dan sediakan toggle cepat "Habis" (BR-04) untuk item yang stoknya menipis di outlet.                                                                  |
| Ketidakcocokan antara Mock API dan Laravel API                  | Integrasi tertunda di Fase 2 karena perbedaan struktur field JSON.       | Gunakan `openapi.yaml` sebagai kontrak tunggal dan validasikan response Laravel API terhadap skema OpenAPI yang sama.                                                                                                      |
| Pesanan _No-Show_ (Pelanggan tidak mengambil pesanan)           | Pemborosan bahan baku & pesanan menggantung di status `SIAP_DIAMBIL`.    | Catat kebijakan operasional penyelesaian pesanan tak terambil di akhir hari (lihat Pertanyaan Terbuka #3) dan pertimbangkan pembayaran digital pada Fase 2.                                                                |
| Perbedaan jam perangkat vs server                               | Pelanggan mengira outlet buka padahal jam ponsel salah, atau sebaliknya. | Jadikan `server_time` dari header/meta API sebagai acuan tampilan countdown/status `is_open_now` di Flutter.                                                                                                               |
| Izin notifikasi ditolak, token kadaluarsa, atau gangguan FCM    | Pelanggan tidak menerima push notification saat pesanan siap atau batal. | Pengiriman asinkron best-effort dengan retry; token `UNREGISTERED` otomatis dihapus; kegagalan akhir tercatat di `failed_jobs`; status pesanan tidak terpengaruh (BR-10); aplikasi tetap memiliki fallback polling 5–10 detik. |
| Penyalahgunaan OTP (email bombing / tebak OTP)                  | Kotak masuk korban dibanjiri, atau akun diambil alih.                    | Rate limit per IP dan per email, OTP 6 digit berumur 10 menit dengan maks 5 percobaan, respons anti-enumerasi (BR-09).                                                                                                     |
| Penghapusan outlet/barista/kategori yang keliru                 | Riwayat hilang atau operasional outlet terhenti.                         | _Soft delete_, proteksi `OUTLET_IN_USE` dan `CATEGORY_IN_USE`, serta dialog konfirmasi di UI (BR-08).                                                                                                                      |

## 12. Pertanyaan Terbuka (Open Questions) untuk Stakeholder

Sebelum pengembangan penuh dimulai, pemilik/stakeholder perlu mengonfirmasi 8 keputusan produk berikut:

1. **Metode Pembayaran di Tahap MVP:**
   Dokumen ini mengasumsikan pembayaran dilakukan di outlet saat pengambilan (_pay at counter_) agar MVP rilis cepat tanpa integrasi payment gateway. Apakah skema bayar di outlet ini disetujui untuk MVP, atau apakah QRIS/e-wallet wajib ada sejak hari pertama?
2. **Cakupan Status Menu "Habis" (Per Outlet vs Global):**
   PRD ini merancang ketersediaan menu per outlet (`outlet_menus.is_available`) agar jika Croissant habis di Sudirman Plaza, karyawan di Kuningan Tower tetap bisa memesan. Apakah pemilik setuju dengan pendekatan per outlet ini?
3. **Kebijakan Pesanan Tidak Diambil (No-Show) Melewati 17.00 WIB:**
   Apa prosedur yang diinginkan untuk pesanan berstatus `SIAP_DIAMBIL` atau `DIPROSES` yang belum diambil hingga outlet tutup pukul 17.00? Apakah barista tetap menandai `SELESAI` manual, atau diperlukan fitur penutupan harian (auto-expire / status khusus pada fase lanjutan)?
4. **Metode Autentikasi Pelanggan (Karyawan Gedung):**
   Apakah login pelanggan cukup menggunakan Email + Password, atau memerlukan OTP WhatsApp/SMS untuk menekan risiko pemesanan fiktif (jika pembayaran masih di outlet)? _(Update 1.1: pemulihan password sudah memakai OTP email; pertanyaan ini kini hanya menyangkut OTP saat registrasi/login.)_
5. **Pemisahan Peran Web: Barista vs Admin:**
   Apakah barista di outlet hanya boleh mengubah status pesanan dan toggle stok "Habis", sementara perubahan harga dan CRUD menu dibatasi khusus untuk peran Admin/Pemilik?
6. **Kebutuhan Real-Time (Polling vs WebSocket):**
   Untuk MVP, auto-refresh polling setiap 5 detik di Web Barista dan fallback polling 5–10 detik di Mobile Pelanggan (mendampingi push notification FCM) sudah memadai dengan kompleksitas infrastruktur rendah. Apakah skema ini dapat diterima sebelum implementasi WebSocket real-time di Fase 2?
7. **Kepemilikan Project Firebase & Prioritas Dukungan iOS (APNs):**
   Push notification MVP menggunakan FCM HTTP v1 API dengan target awal perangkat Android tanpa biaya per pesan. Apakah akun/project Firebase resmi KopiKita sudah disiapkan untuk menampung kredensial Service Account produksi, dan kapan target prioritas aktivasi sertifikat APNs untuk pengguna iOS di Fase 2?
8. **Kebijakan Penghapusan & Penonaktifan Data Master:**
   Dokumen ini mengasumsikan outlet, kategori, dan barista dihapus secara soft delete, dan outlet tidak dapat dihapus selama masih ada pesanan/staf aktif. Apakah kebijakan ini sesuai, atau pemilik menginginkan penghapusan permanen / arsip tertentu?
