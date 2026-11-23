# KopiKita Pre-Order System

Sistem **Pre-Order Terintegrasi (MVP — Fase 1)** untuk **3 outlet perkantoran KopiKita** (`OUT-01` Sudirman Plaza, `OUT-02` Kuningan Tower, dan `OUT-03` SCBD Hub). Aplikasi ini dirancang untuk memangkas waktu tunggu pelanggan di kasir pada jam sibuk pagi (**08.00 WIB**) dan jam istirahat siang (**12.00 WIB**) dari rata-rata ~20 menit menjadi **< 3–5 menit** melalui pemesanan awal dari aplikasi mobile dan serah terima cepat menggunakan **kode pengambilan 6 karakter**.

- **Zona Waktu Sistem:** `Asia/Jakarta` (WIB / UTC+7)
- **Bahasa Antarmuka & Dokumentasi:** Bahasa Indonesia
- **Referensi Spesifikasi:** PRD v1.0 (MVP — Operasional 3 Outlet Perkantoran)

---

## Dokumentasi & Rangkuman Hasil Pekerjaan

- **[Rangkuman Hasil Pekerjaan & Progres MVP (Google Docs)](https://docs.google.com/document/d/1KwIjOQ6ur4fi_Df2J2RGtC28voJJsIXJJIP1296rP5w/edit?usp=sharing)** — Dokumen rangkuman progres pengembangan tim hingga status stabil pada cabang `main`.
- **[Analisis Teknis, ERD, Kontrak API & Breakdown Issue](docs/ANALYSIS.md)** — Rancangan skema database, matriks transisi status, dan 15 issue GitHub.
- **[Kontrak API OpenAPI 3.0](docs/openapi.yaml)** — Spesifikasi kontrak tunggal untuk seluruh 17 endpoint API v1.

---

## Tech Stack & Arsitektur

- **Backend API (`backend/`):** Laravel 13 (PHP `^8.3`), Laravel Sanctum 4, MySQL 8.0+ (`InnoDB`).
- **Mock API (`mock-api/`):** Server PHP lokal (`mock-api/server.php` + `mock-api/state.json`) berbasis kontrak `docs/openapi.yaml` dengan dukungan header simulasi `X-Mock-Scenario`.
- **Web Barista & Admin (`web/`):** React 19, Vite 8, Tailwind CSS 4, DaisyUI 5, Zustand, TanStack React Query, Lucide Icons.
- **Mobile Pelanggan (`mobile/`):** Flutter (Dart SDK `^3.12.2`), `flutter_secure_storage`, `google_fonts`, `phosphor_flutter`.

---

## Struktur Direktori

```text
KopiKita/
├── backend/      # REST API Laravel 13, migrasi MySQL 8 tabel, seeder & feature tests
├── web/          # Dashboard Web Barista & Admin (React SPA + Vite)
├── mobile/       # Aplikasi Mobile Pelanggan (Flutter Light/Dark Mode)
├── mock-api/     # Server Mock API lokal & state fixture untuk pengembangan paralel
├── docs/         # Dokumentasi teknis (ANALYSIS.md, openapi.yaml)
└── README.md     # Ringkasan proyek, progres tim & panduan menjalankan lokal
```

---

## Peran Pengguna (RBAC) & Fitur Utama MVP

### Profil & Hak Akses Peran

| Peran (`role`) | Platform | Cakupan Akses Utama |
| :--- | :--- | :--- |
| **`customer`** | Aplikasi Mobile (Flutter) | Registrasi (wajib nomor HP), login, memilih salah satu dari 3 outlet, eksplorasi katalog 12 menu, mengelola keranjang belanja, membuat pre-order (maks 5 porsi/menu), memantau status pesanan, dan membatalkan pesanan saat status `MENUNGGU`. |
| **`barista`** | Dashboard Web (React) | Login staf, memantau antrean pesanan FIFO khusus pada `outlet_id` penugasannya, memajukan status pesanan bertahap, membatalkan pesanan pada status `MENUNGGU`, mencari kode pengambilan 6 karakter, dan toggle stok menu (`Tersedia`/`Habis`) di outletnya. |
| **`admin`** | Dashboard Web (React) | Seluruh kemampuan operasional barista lintas **3 outlet** melalui *outlet switcher*, ditambah pengelolaan CRUD master menu & kategori. |

### Ruang Lingkup di Luar MVP (Fase Berikutnya)

Untuk menjaga kecepatan rilis Fase 1, fitur berikut belum masuk dalam cakupan MVP:
- Integrasi *payment gateway* online (QRIS / Virtual Account / E-Wallet) — pada MVP pembayaran dilakukan di outlet saat pengambilan (*pay at counter*).
- Push Notification (FCM) & WebSocket *full real-time* — pada MVP pembaruan status menggunakan *polling* berkala (5–10 detik) dan *pull-to-refresh*.
- Program loyalitas, poin, dan kode promo/diskon.
- Kustomisasi *topping*/gula/es kompleks (*modifier matrix*) dengan harga tambahan.
- Penjadwalan jam pengambilan masa depan (*scheduled pickup*) dan estimasi waktu tunggu berbasis AI/ML.
- Integrasi printer struk termal / mesin POS eksternal serta manajemen inventori bahan baku.

---

## 7 Aturan Bisnis Inti (`BR-01` s.d. `BR-07`)

Seluruh aturan bisnis berikut ditegakkan secara ketat di sisi **Backend Laravel & MySQL** sebagai *Single Source of Truth*:

| Kode | Aturan Bisnis | Penegakan Teknis |
| :--- | :--- | :--- |
| **BR-01** | **Siklus Status & Pembatalan Terbatas** | Pesanan memiliki 5 status: `MENUNGGU` → `DIPROSES` → `SIAP_DIAMBIL` → `SELESAI`, dan `DIBATALKAN`. Pembatalan hanya diizinkan saat status `MENUNGGU` dan dilindungi `DB::transaction()` + `SELECT ... FOR UPDATE` untuk mencegah *race condition*. |
| **BR-02** | **Larangan Lompat atau Mundur Status** | Perubahan status hanya boleh maju satu langkah sesuai alur yang sah; tidak boleh melompat, mundur, atau keluar dari status terminal (`SELESAI` / `DIBATALKAN`). |
| **BR-03** | **Maksimal 5 Porsi per Menu** | Kuantitas tiap `menu_id` dalam satu pesanan dibatasi `1–5` porsi (menggabungkan baris item duplikat terlebih dahulu di server sebelum validasi dan dijaga oleh constraint `CHECK (quantity BETWEEN 1 AND 5)`). |
| **BR-04** | **Menu "Habis" Tidak Dapat Dipesan** | Ketersediaan menu dikelola independen per outlet pada tabel `outlet_menus`. Menu berstatus `is_available = false` atau nonaktif ditolak saat checkout (`422 MENU_UNAVAILABLE`). |
| **BR-05** | **Harga Bersifat Imutabel (*Price Snapshot*)** | Nama menu dan harga satuan disalin ke kolom `menu_name_snapshot` dan `unit_price_snapshot` saat checkout sehingga perubahan harga master atau *soft delete* menu tidak mengubah riwayat pesanan lama. |
| **BR-06** | **Kode Pengambilan 6 Karakter Unik/Hari** | Setiap pesanan mendapat `pickup_code` sepanjang 6 karakter huruf besar & angka bebas karakter ambigu (`0`, `O`, `1`, `I`, `L` dikecualikan) dengan constraint unik `UNIQUE (pickup_date, pickup_code)`. |
| **BR-07** | **Jam Operasional 07.00–17.00 WIB** | Validasi jam buka/tutup menggunakan waktu server `Asia/Jakarta`. Pesanan baru di luar rentang `07:00:00`–`17:00:00 WIB` ditolak (`422 OUTLET_CLOSED`). |

---

## Seed Data & Akun Uji Bawaan

### Master Data Bawaan (`php artisan migrate:fresh --seed` & Mock API)

- **3 Outlet Perkantoran (Jam Operasional `07.00–17.00 WIB`):**
  1. `OUT-01` — **KopiKita Sudirman Plaza** (*Lobby Utara, Gedung Sudirman Plaza*)
  2. `OUT-02` — **KopiKita Kuningan Tower** (*Lt. 2 Food Promenade, Menara Kuningan*)
  3. `OUT-03` — **KopiKita SCBD Hub** (*Lt. Mezzanine, Gedung SCBD Office Hub*)
- **4 Kategori Menu:** `Kopi Susu`, `Kopi Klasik`, `Non-Kopi`, dan `Roti & Camilan`.
- **12 Menu Awal (3 menu per kategori) & 36 Kombinasi Stok Outlet:** Secara bawaan seluruh menu tersedia, kecuali `MN-10` (*Butter Croissant*) di `OUT-01` dan `MN-07` (*Iced Matcha Latte*) di `OUT-02` yang diset `is_available = false` untuk menguji skenario menu habis (`BR-04`).

### Akun Uji Bawaan

Seluruh akun uji menggunakan kata sandi **`password`**:

| Email | Peran (`role`) | `outlet_id` | Keterangan |
| :--- | :--- | :---: | :--- |
| `customer1@kopikita.test` | `customer` | `null` | Akun pelanggan mobile (`phone_number: 081234567890`) |
| `barista.sudirman@kopikita.test` | `barista` | `1` | Barista khusus `OUT-01` (KopiKita Sudirman Plaza) |
| `barista.kuningan@kopikita.test` | `barista` | `2` | Barista khusus `OUT-02` (KopiKita Kuningan Tower) |
| `admin@kopikita.test` | `admin` | `null` | Admin operasional lintas seluruh 3 outlet |

---

## Tim Pengembang & Progres MVP (Stabil di `main`)

Hingga status stabil terbaru di cabang `main`, progres keseluruhan mencapai **8 dari 15 issue (53,3%)**:

| Platform / Modul | PIC | Issue Selesai & Stabil di `main` | Issue Tersisa | Capaian |
| :--- | :--- | :--- | :--- | :---: |
| **Backend & API (`backend/`, `mock-api/`)** | **Teddy** | `API-01`, `API-02`, `API-03`, `API-04` | `API-05`, `API-06` | **4 / 6 (66,7%)** |
| **Frontend Web (`web/`)** | **Zaki** | `FE-01`, `FE-02` | `FE-03`, `FE-04` | **2 / 4 (50,0%)** |
| **Mobile (`mobile/`)** | **Kim** | `MOB-01`, `MOB-02` | `MOB-03`, `MOB-04`, `MOB-05` | **2 / 5 (40,0%)** |
| **Total MVP** | **3 Orang** | **8 Issue Selesai** | **7 Issue Tersisa** | **8 / 15 (53,3%)** |

Untuk rincian capaian per issue, pemetaan kebutuhan fungsional, status penegakan 7 aturan bisnis, serta rencana tindak lanjut fase integrasi, lihat **[Rangkuman Hasil Pekerjaan & Progres MVP (Google Docs)](https://docs.google.com/document/d/1KwIjOQ6ur4fi_Df2J2RGtC28voJJsIXJJIP1296rP5w/edit?usp=sharing)**.

---

## Panduan Menjalankan Proyek Lokal

### 1. Backend Laravel (`backend/`)

```bash
cd backend
composer install
cp .env.example .env
# Sesuaikan DB_CONNECTION=mysql serta DB_DATABASE, DB_USERNAME, dan DB_PASSWORD pada .env
php artisan key:generate
php artisan migrate:fresh --seed
php artisan serve
```

API Laravel berjalan di `http://localhost:8000/api/v1`.

### 2. Mock API (`mock-api/`)

Untuk pengembangan atau pengujian paralel Web dan Mobile tanpa bergantung pada database lokal:

```bash
php -S 0.0.0.0:4010 mock-api/server.php
```

Mock API berjalan di `http://localhost:4010/api/v1` dan mendukung header `X-Mock-Scenario` untuk menyimulasikan error bisnis (`OUTLET_CLOSED`, `MENU_UNAVAILABLE`, `MAX_QUANTITY_EXCEEDED`, `INVALID_STATUS_TRANSITION`, `ORDER_CANNOT_BE_CANCELLED`).

### 3. Frontend Web Barista & Admin (`web/`)

```bash
cd web
npm install
cp .env.example .env
# Atur VITE_API_BASE_URL=http://localhost:8000/api/v1 (atau http://localhost:4010/api/v1 untuk Mock API)
npm run dev
```

### 4. Aplikasi Mobile Pelanggan (`mobile/`)

```bash
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://localhost:4010/api/v1
```

> **Catatan Konfigurasi Mobile:** Ubah nilai `--dart-define=API_BASE_URL=http://localhost:8000/api/v1` untuk menghubungkan langsung ke server Laravel API, atau tambahkan `--dart-define=USE_MOCK_API=true` untuk menjalankan mode mock *in-app* secara offline.
