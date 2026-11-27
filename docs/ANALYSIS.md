# Analisis Teknis & Perancangan Sistem — KopiKita Pre-Order

| Atribut           | Detail                                                                                                                                    |
| ----------------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| Produk            | KopiKita Pre-Order System (MVP — 3 Outlet Perkantoran)                                                                                    |
| Tech Stack        | Laravel API (Backend), React (Web Barista/Admin), Flutter (Mobile Pelanggan), MySQL (Database), SMTP Email (OTP), Firebase Cloud Messaging (FCM HTTP v1 API) |
| Referensi Dokumen | `PRD.md`, `DESIGN.md`, `design/tokens.css`                                                                                                                     |
| Tanggal           | 23 November 2026 (revisi 1.1: 25 November 2026; revisi 1.2: 26 November 2026; revisi 1.3: 27 November 2026)                                                  |
| Zona Waktu Sistem | `Asia/Jakarta` (WIB / UTC+7)                                                                                                              |

## Catatan Revisi 1.1 (25 November 2026)

| Area             | Perubahan pada dokumen ini                                                                                                                                                                                         |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| ERD              | Kolom baru `deleted_at` (outlets, users, categories), `users.profile_photo_path`; tabel baru `whatsapp_notifications` dan `password_reset_otps` (total 10 tabel aplikasi).                                         |
| Kontrak API      | Dari 17 menjadi **39 endpoint**: reset password OTP (3), pengaturan akun (4), riwayat pesanan staf (2), CRUD outlet (5), CRUD user (5), CRUD kategori (3). Contoh request/response #10–#13, kamus error diperluas. |
| Alur & integrasi | Bagian baru 3.5 (reset password OTP + rate limit) dan 3.6 (notifikasi WhatsApp Fonnte). Bagian 4.3/4.4 diberi catatan pemicu WA.                                                                                   |
| Breakdown task   | Dari 16 menjadi **26 issue**: `API-07`–`API-12`, `FE-06`–`FE-08`, `MOB-06`. Beberapa kriteria lama disesuaikan (jumlah outlet dinamis, jam operasional per outlet).                                                |

## Catatan Revisi 1.2 (26 November 2026)

| Area             | Perubahan pada dokumen ini                                                                                                                   |
| ---------------- | -------------------------------------------------------------------------------------------------------------------------------------------- |
| ERD              | Tabel `whatsapp_notifications` dihapus; `password_reset_otps` dirampingkan (`email` PK, tanpa `reset_token_*`) — total **9 tabel aplikasi**. |
| Kontrak API      | 39 → **38 endpoint**: `verify-reset-otp` dihapus; `reset-password` menerima OTP langsung; error `RESET_TOKEN_INVALID` dihapus.               |
| Alur & integrasi | 3.5 menjadi alur 2 langkah; 3.6 menjadi notifikasi `SIAP_DIAMBIL` tanpa tabel log (best-effort, idempoten via state machine).                |
| Breakdown task   | API-01 (9 tabel), API-02 (38 endpoint), API-11, API-12, FE-08, MOB-06 disesuaikan; QA-25–QA-30 direvisi di `PRD.md`.                         |

## Catatan Revisi 1.3 (27 November 2026)

| Area             | Perubahan pada dokumen ini                                                                                                                                                                                                                                                                  |
| ---------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| ERD              | Batalnya Fonnte WhatsApp; ditambah tabel **`user_device_tokens`** (`1:N` dari `users`) untuk multi-device FCM token — total **10 tabel aplikasi**.                                                                                                                                         |
| Kontrak API      | 38 → **40 endpoint**: ditambah `POST /api/v1/device-tokens` dan `DELETE /api/v1/device-tokens` (khusus `customer`), serta contoh #14.                                                                                                                                                       |
| Alur & integrasi | Bagian 3.6 diganti penuh menjadi **Push Notification Otomatis Mobile (FCM HTTP v1 API)** untuk dua pemicu (`DIPROSES → SIAP_DIAMBIL` dan `MENUNGGU → DIBATALKAN` oleh staf); `BR-09` ikut membersihkan `user_device_tokens`.                                                                |
| Breakdown task   | 26 → **27 issue**: `API-01` (10 tabel), `API-02` (40 endpoint), `API-11` (hapus `user_device_tokens`), `API-12` (Backend FCM HTTP v1 + device token), `MOB-06` (helper text HP), dan issue baru **`MOB-07`** (Push Notification FCM Flutter). `QA-28`–`QA-31` disesuaikan di `PRD.md`. |

## 1. Pertanyaan & Asumsi

> [!NOTE]
> Bagian Pertanyaan & Asumsi dilewati sementara sesuai arahan tim saat ini dan akan dilengkapi pada revisi berikutnya sebelum finalisasi PR. Seluruh perancangan ERD, kontrak API, aturan transisi status, dan breakdown tugas di bawah ini mengacu langsung pada kebutuhan bisnis di `PRD.md` dan sistem desain di `DESIGN.md`.

### 1.1 Asumsi Revisi 1.1 (perlu dikonfirmasi tim)

Keputusan desain berikut dipilih karena permintaan fitur belum merinci detailnya. Ubah bila tidak sesuai.

- Soft delete untuk outlet, kategori, dan barista agar riwayat pesanan, log status, dan menu tetap utuh. Outlet tidak bisa dihapus selama ada pesanan aktif/staf aktif (`OUTLET_IN_USE`); kategori tidak bisa dihapus selama dipakai menu aktif (`CATEGORY_IN_USE`).
- Jam operasional per outlet. Karena outlet kini dapat ditambah/diubah Admin, BR-07 membaca `open_time`–`close_time` milik outlet (default seed 07:00–17:00), bukan konstanta.
- Akun admin tidak dikelola lewat API/UI (dibuat via seeder). CRUD user hanya untuk `barista`; `customer` hanya dibaca (`USER_NOT_MANAGEABLE` bila ada upaya ubah/hapus).
- Riwayat pesanan berupa endpoint terpisah dari antrean (`/admin/orders/history`) dengan default status final `SELESAI,DIBATALKAN`, berpaginasi; barista otomatis dikunci ke outletnya.
- Reset password **2 langkah** (kirim OTP → set password baru dengan OTP dalam satu request) agar alur lebih ringkas; tahap `reset_token` dihapus. OTP 6 digit, 10 menit, maks 5 kali salah; respons anti-enumerasi akun.
- Foto profil disimpan di disk `public` (JPG/PNG/WebP, maks 2 MB); `profile_photo_url` berupa URL absolut. Ganti email tanpa verifikasi pada MVP.
- Push notification mobile memakai **FCM HTTP v1 API** dengan target MVP **Android terlebih dahulu** (field `platform` sudah mendukung `android|ios`; sertifikat APNs iOS bersifat opsional/pasca-MVP). Pemicu hanya transisi `DIPROSES → SIAP_DIAMBIL` dan `MENUNGGU → DIBATALKAN` oleh barista/admin (pembatalan mandiri pelanggan tidak memicu push), berjalan asinkron via queue (`afterCommit()`), idempoten via state machine, best-effort tanpa tabel log, serta auto-prune untuk token `UNREGISTERED`. Multi-device via `user_device_tokens`, dan tidak ada toggle opt-out terpisah di dalam aplikasi (mengikuti izin OS, dengan fallback polling 5–10 detik). `phone_number` pelanggan tetap wajib untuk kontak darurat/pembatalan barista (BR-04).

## 2. Entity Relationship Diagram (ERD)

### 2.1 Diagram Relasi Tabel (MySQL 8.0+ / InnoDB)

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
        varchar image_url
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
        timestamp cancelled_at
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

### 2.2 Ringkasan Entitas, Kolom Penting, Constraint & Relasi

| Tabel               | Kolom Penting                                                                                                                                                                                                                            | Constraint & Index Kunci                                                                                                                                                                                                         | Relasi & Penegakan Aturan Bisnis                                                                                                                                                                                                                        |
| ------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| outlets             | `id`, `code`, `name`, `location_detail`, `open_time` (default `07:00:00`), `close_time` (default `17:00:00`), `is_active`, `deleted_at`                                                                                                  | PK (`id`), UNIQUE (`code`)                                                                                                                                                                                                       | Menjadi acuan lokasi dan jam operasional per outlet (default **07.00–17.00 WIB**, BR-07). Dikelola Admin dengan _soft delete_ (BR-08). Terhubung 1:N ke `users` (staf), `outlet_menus`, dan `orders`.                                                   |
| users               | `id`, `name`, `email`, `phone_number` (`VARCHAR(20)`), `password_hash`, `role` (`customer`, `barista`, `admin`), `outlet_id` (`NULL` untuk customer/admin), `profile_photo_path` (`VARCHAR(255)`, `NULLABLE`), `is_active`, `deleted_at` | PK (`id`), UNIQUE (`email`), INDEX (`role`, `outlet_id`), FK (`outlet_id`) -> `outlets.id`                                                                                                                                       | Memisahkan hak akses RBAC. `phone_number` wajib bagi `customer` (`NULLABLE` untuk staf) agar barista dapat menghubungi pelanggan jika pesanan harus dibatalkan saat stok habis (BR-04).                                                                 |
| categories          | `id`, `name`, `slug`, `icon` (`VARCHAR(100)`, `NULLABLE`), `sort_order`, `deleted_at`                                                                                                                                                    | PK (`id`), UNIQUE (`slug`), INDEX (`sort_order`)                                                                                                                                                                                 | Mengelompokkan 12 menu awal ke dalam 4 kategori (Kopi Susu, Kopi Klasik, Non-Kopi, Roti & Camilan), dengan `icon` menyimpan identifier ikon Lucide (`coffee`, `cup-soda`, `croissant`) atau path ikon kategori.                                         |
| menus               | `id`, `category_id`, `code`, `name`, `description`, `base_price` (`INT UNSIGNED`), `image_url` (`VARCHAR(255)`, `NULLABLE`), `is_active`, `deleted_at`                                                                                   | PK (`id`), UNIQUE (`code`), INDEX (`category_id`, `is_active`), FK (`category_id`) -> `categories.id`                                                                                                                            | Master menu, URL/path gambar thumbnail menu (`image_url`, `NULL` fallback ke ikon placeholder `Coffee`), dan harga dasar dalam IDR penuh (tanpa desimal). Soft delete (`deleted_at`) menjaga integritas riwayat pesanan lama.                           |
| outlet_menus        | `id`, `outlet_id`, `menu_id`, `is_available`, `updated_at`                                                                                                                                                                               | PK (`id`), UNIQUE `uq_outlet_menus` (`outlet_id`, `menu_id`), INDEX (`outlet_id`, `is_available`)                                                                                                                                | Mengelola status "Habis" secara independen per outlet (BR-04) tanpa memengaruhi outlet lainnya.                                                                                                                                                         |
| orders              | `id`, `outlet_id`, `customer_id`, `pickup_code` (`CHAR(6)`), `pickup_date` (`DATE`), `status`, `total_amount` (`INT UNSIGNED`), `customer_note`, `cancel_reason`, `cancelled_at`, `created_at`                                           | PK (`id`), UNIQUE `uq_orders_pickup_date_code` (`pickup_date`, `pickup_code`), INDEX `idx_orders_outlet_status_created` (`outlet_id`, `status`, `created_at`), INDEX `idx_orders_customer_created` (`customer_id`, `created_at`) | Menjamin kode pengambilan 6 karakter unik per hari (BR-06), urutan antrean FIFO barista di jam sibuk, serta status siklus pesanan (BR-01, BR-02).                                                                                                       |
| order_items         | `id`, `order_id`, `menu_id`, `menu_name_snapshot`, `unit_price_snapshot` (`INT UNSIGNED`), `quantity` (`TINYINT UNSIGNED`), `subtotal` (`INT UNSIGNED`)                                                                                  | PK (`id`), INDEX (`order_id`), CHECK (`quantity BETWEEN 1 AND 5`)                                                                                                                                                                | Menegakkan batas maksimal 5 porsi per menu (BR-03) dan membekukan harga saat checkout agar perubahan harga menu di masa depan tidak mengubah pesanan lama (BR-05).                                                                                      |
| order_status_logs   | `id`, `order_id`, `from_status` (`NULLABLE`), `to_status`, `changed_by_user_id`, `changed_at`                                                                                                                                            | PK (`id`), INDEX (`order_id`, `changed_at`)                                                                                                                                                                                      | Audit trail setiap perpindahan status pesanan untuk pelacakan operasional dan SLA respon barista.                                                                                                                                                       |
| password_reset_otps | `email` (PK, `VARCHAR(150)`), `otp_hash`, `attempts` (`TINYINT UNSIGNED DEFAULT 0`), `expires_at`, `last_sent_at` (`NULLABLE`)                                                                                                           | PK (`email`)                                                                                                                                                                                                                     | Satu OTP aktif per email (upsert menghanguskan OTP lama); OTP ter-hash 10 menit, maks 5 percobaan (BR-09). Tidak memakai FK ke `users` agar pencarian tidak membocorkan keberadaan akun; baris dihapus setelah reset sukses atau dibersihkan terjadwal. |
| user_device_tokens  | `id`, `user_id` (FK -> `users.id` ON DELETE CASCADE), `token` (`VARCHAR(255)`), `platform` (`ENUM('android','ios')`), `last_used_at` (`TIMESTAMP`), `created_at`, `updated_at`                                                         | PK (`id`), UNIQUE `uq_user_device_tokens_token` (`token`), INDEX `idx_user_device_tokens_user_id` (`user_id`)                                                                                                                     | Menyimpan FCM device token pelanggan (multi-device `1:N`). Upsert berdasarkan `token` otomatis memindahkan `user_id` saat ganti akun di perangkat sama; token `UNREGISTERED` otomatis dihapus (BR-10).                                                |

## 3. Kontrak API (Laravel REST API & Mock API)

### 3.1 Konvensi Umum & Strategi Mock API

- **Base URL:** `/api/v1`
- **Autentikasi:** Laravel Sanctum Bearer Token pada header `Authorization: Bearer <token>` untuk seluruh endpoint selain registrasi dan login.
- **Header Standar:** `Accept: application/json` dan `Content-Type: application/json`.
- **Format Envelope Sukses:** Seluruh respons sukses mengembalikan `{ "success": true, "message": "...", "meta": { "server_time": "ISO-8601 WIB" }, "data": ... }`.
- **Format Envelope Error:** Seluruh respons error mengembalikan `{ "success": false, "error": { "code": "...", "message": "...", "details": ... } }`.
- **Paginasi:** Endpoint daftar berpaginasi menerima `?page=` dan `?per_page=` (default 15, maks 100) dan menambahkan `meta.pagination{ current_page, per_page, total, last_page }`.
- **Rate limit:** Pelanggaran mengembalikan `429` dengan `error.code = TOO_MANY_REQUESTS`, `details.retry_after_seconds`, dan header `Retry-After`.
- **Simulasi Error di Mock API:** Tim mobile (Flutter) dan frontend (React) dapat mengirim header `X-Mock-Scenario: OUTLET_CLOSED | MENU_UNAVAILABLE | MAX_QUANTITY_EXCEEDED | INVALID_STATUS_TRANSITION | ORDER_CANNOT_BE_CANCELLED | OTP_INVALID | TOO_MANY_REQUESTS` ke Mock API untuk menguji tampilan error tanpa menunggu backend selesai.

### 3.2 Daftar Lengkap Endpoint (40 Endpoint MVP)

| Grup              | Method | Endpoint                                                     | Peran Diizinkan      | Keterangan & Aturan Bisnis                                                                                                                                                                        |
| ----------------- | ------ | ------------------------------------------------------------ | -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Auth              | POST   | /api/v1/auth/register                                        | Publik               | Registrasi akun `customer`; wajib menyertakan `phone_number`.                                                                                                                                     |
| Auth              | POST   | /api/v1/auth/login                                           | Publik               | Login pelanggan, barista, atau admin; mengembalikan token Sanctum.                                                                                                                                |
| Auth              | POST   | /api/v1/auth/logout                                          | Semua terautentikasi | Mencabut token sesi aktif.                                                                                                                                                                        |
| Auth              | GET    | /api/v1/auth/me                                              | Semua terautentikasi | Mengambil profil pengguna login beserta `meta.server_time`.                                                                                                                                       |
| Katalog           | GET    | /api/v1/outlets                                              | Semua terautentikasi | Daftar outlet aktif beserta jam buka dan flag `is_open_now` (BR-07).                                                                                                                              |
| Katalog           | GET    | /api/v1/categories                                           | Semua terautentikasi | Daftar kategori menu aktif terurut berdasarkan `sort_order` beserta `icon`.                                                                                                                       |
| Katalog           | GET    | /api/v1/outlets/{outletId}/menus                             | Semua terautentikasi | Daftar menu per outlet lengkap dengan `image_url` dan `is_available` (BR-04); dukung `?category_id=` & `?search=`.                                                                                |
| Pesanan (Mobile)  | POST   | /api/v1/orders                                               | customer             | Membuat pesanan baru (`outlet_id`, `pickup_date` opsional, `items`, `customer_note`); prasyarat `phone_number` (`PHONE_NUMBER_REQUIRED`) dan maks 3 pesanan aktif (`ACTIVE_ORDER_LIMIT_REACHED`); menegakkan BR-03 s.d. BR-07. |
| Pesanan (Mobile)  | GET    | /api/v1/orders                                               | customer             | Daftar pesanan milik pelanggan login; filter `?scope=active` atau `?scope=history`.                                                                                                               |
| Pesanan (Mobile)  | GET    | /api/v1/orders/{orderId}                                     | customer             | Detail pesanan milik sendiri (item snapshot, pickup code, log status).                                                                                                                            |
| Pesanan (Mobile)  | POST   | /api/v1/orders/{orderId}/cancel                              | customer             | Membatalkan pesanan milik sendiri khusus jika status masih `MENUNGGU` (BR-01).                                                                                                                    |
| Operasional (Web) | GET    | /api/v1/admin/outlets/{outletId}/orders                      | barista, admin       | Antrean FIFO per outlet beserta `customer` (`name`, `phone_number`) untuk kontak pembatalan (BR-04); filter `?status=`, `?pickup_code=`, `?date=today`. Barista dibatasi ke `outlet_id` miliknya. |
| Operasional (Web) | PATCH  | /api/v1/admin/outlets/{outletId}/orders/{orderId}/status     | barista, admin       | Mengubah status sesuai transisi sah (BR-01, BR-02) menggunakan `SELECT ... FOR UPDATE`; `DIBATALKAN` wajib menyertakan `cancel_reason` (min 5 karakter).                                          |
| Operasional (Web) | PATCH  | /api/v1/admin/outlets/{outletId}/menus/{menuId}/availability | barista, admin       | Toggle cepat status `is_available` (`true`/`false`) per outlet (BR-04).                                                                                                                           |
| Master Menu (Web) | POST   | /api/v1/admin/menus                                          | admin                | Menambah menu baru (termasuk detail gambar `image_url`) dan menginisialisasi `outlet_menus` di semua outlet aktif.                                                                                |
| Master Menu (Web) | PUT    | /api/v1/admin/menus/{menuId}                                 | admin                | Mengubah detail/gambar (`image_url`)/harga menu tanpa mengubah pesanan lama (BR-05).                                                                                                              |
| Master Menu (Web) | DELETE | /api/v1/admin/menus/{menuId}                                 | admin                | Soft delete menu agar tidak bisa dipesan lagi tanpa merusak data historis.                                                                                                                        |
| Auth (Reset)      | POST   | /api/v1/auth/forgot-password                                 | Publik               | Kirim OTP 6 digit ke email; respons selalu sama (BR-09). Rate limit 5/menit/IP + 1/60 detik & 5/jam per email.                                                                                    |
| Auth (Reset)      | POST   | /api/v1/auth/reset-password                                  | Publik               | Set password baru dengan OTP (`email`, `otp`, `password`, `password_confirmation`); semua token user dicabut (BR-09).                                                                             |
| Pengaturan        | PUT    | /api/v1/profile                                              | Semua terautentikasi | Ubah `name`, `email`, `phone_number` (wajib bagi `customer`).                                                                                                                                     |
| Pengaturan        | POST   | /api/v1/profile/photo                                        | Semua terautentikasi | Unggah/ganti foto profil (`multipart/form-data`, JPG/PNG/WebP, maks 2 MB).                                                                                                                        |
| Pengaturan        | DELETE | /api/v1/profile/photo                                        | Semua terautentikasi | Hapus foto profil.                                                                                                                                                                                |
| Pengaturan        | PUT    | /api/v1/profile/password                                     | Semua terautentikasi | Ganti password; wajib `current_password`; token lain dicabut.                                                                                                                                     |
| Riwayat (Web)     | GET    | /api/v1/admin/orders/history                                 | barista, admin       | Riwayat pesanan berpaginasi; filter `outlet_id`, `status`, `date_from`, `date_to`, `search`. Barista dikunci ke outletnya (BR-08).                                                                |
| Riwayat (Web)     | GET    | /api/v1/admin/orders/{orderId}                               | barista, admin       | Detail pesanan + `status_logs`; barista hanya outlet sendiri.                                                                                                                                     |
| Outlet (Web)      | GET    | /api/v1/admin/outlets                                        | admin                | Daftar semua outlet termasuk nonaktif, berpaginasi; filter `search`, `is_active`.                                                                                                                 |
| Outlet (Web)      | GET    | /api/v1/admin/outlets/{outletId}                             | admin                | Detail outlet.                                                                                                                                                                                    |
| Outlet (Web)      | POST   | /api/v1/admin/outlets                                        | admin                | Tambah outlet + inisialisasi `outlet_menus` untuk semua menu.                                                                                                                                     |
| Outlet (Web)      | PUT    | /api/v1/admin/outlets/{outletId}                             | admin                | Ubah data, jam operasional, atau status aktif.                                                                                                                                                    |
| Outlet (Web)      | DELETE | /api/v1/admin/outlets/{outletId}                             | admin                | Soft delete; `422 OUTLET_IN_USE` bila ada pesanan/staf aktif.                                                                                                                                     |
| User (Web)        | GET    | /api/v1/admin/users                                          | admin                | Daftar `barista` + `customer` (baca saja), berpaginasi; filter `role`, `outlet_id`, `is_active`, `search`.                                                                                        |
| User (Web)        | GET    | /api/v1/admin/users/{userId}                                 | admin                | Detail barista/customer (akun admin → `404`).                                                                                                                                                     |
| User (Web)        | POST   | /api/v1/admin/users                                          | admin                | Buat akun `barista` (wajib `outlet_id`).                                                                                                                                                          |
| User (Web)        | PUT    | /api/v1/admin/users/{userId}                                 | admin                | Ubah barista; customer → `403 USER_NOT_MANAGEABLE`.                                                                                                                                               |
| User (Web)        | DELETE | /api/v1/admin/users/{userId}                                 | admin                | Soft delete barista + cabut token; customer → `403 USER_NOT_MANAGEABLE`.                                                                                                                          |
| Kategori (Web)    | POST   | /api/v1/admin/categories                                     | admin                | Tambah kategori (`name`, `slug`, `icon`, `sort_order`).                                                                                                                                           |
| Kategori (Web)      | PUT    | /api/v1/admin/categories/{categoryId}                        | admin                | Ubah kategori.                                                                                                                                                                                    |
| Kategori (Web)      | DELETE | /api/v1/admin/categories/{categoryId}                        | admin                | Soft delete; `422 CATEGORY_IN_USE` bila masih dipakai menu aktif.                                                                                                                                 |
| Notifikasi (Mobile) | POST   | /api/v1/device-tokens                                        | customer             | Mendaftarkan atau memperbarui (`upsert`) FCM device token (`token`, `platform: android\|ios`); otomatis memindahkan `user_id` bila token dipakai akun lain di perangkat sama (BR-10).              |
| Notifikasi (Mobile) | DELETE | /api/v1/device-tokens                                        | customer             | Menghapus FCM device token milik akun login saat logout (`token`); bersifat idempoten (BR-10).                                                                                                    |

### 3.3 Contoh Request & Response Endpoint Inti

**1. `POST /api/v1/auth/register` (Wajib Nomor HP)**

Request:

```json
{
  "name": "Rina Pratiwi",
  "email": "rina.pratiwi@perkantoran.id",
  "phone_number": "081234567890",
  "password": "Password123!"
}
```

Response `201 Created`:

```json
{
  "success": true,
  "message": "Registrasi berhasil",
  "meta": { "server_time": "2026-11-23T07:50:00+07:00" },
  "data": {
    "token": "1|kopikita_sanctum_token_sample",
    "user": {
      "id": 15,
      "name": "Rina Pratiwi",
      "email": "rina.pratiwi@perkantoran.id",
      "phone_number": "081234567890",
      "role": "customer",
      "outlet_id": null
    }
  }
}
```

**2. `GET /api/v1/outlets`**

Response `200 OK`:

```json
{
  "success": true,
  "message": "Daftar outlet berhasil dimuat",
  "meta": { "server_time": "2026-11-23T08:02:10+07:00" },
  "data": [
    {
      "id": 1,
      "code": "OUT-01",
      "name": "KopiKita Sudirman Plaza",
      "location_detail": "Lobby Utara, Gedung Sudirman Plaza",
      "open_time": "07:00:00",
      "close_time": "17:00:00",
      "is_open_now": true
    },
    {
      "id": 2,
      "code": "OUT-02",
      "name": "KopiKita Kuningan Tower",
      "location_detail": "Lt. 2 Food Promenade, Menara Kuningan",
      "open_time": "07:00:00",
      "close_time": "17:00:00",
      "is_open_now": true
    },
    {
      "id": 3,
      "code": "OUT-03",
      "name": "KopiKita SCBD Hub",
      "location_detail": "Lt. Mezzanine, Gedung SCBD Office Hub",
      "open_time": "07:00:00",
      "close_time": "17:00:00",
      "is_open_now": true
    }
  ]
}
```

**3. `GET /api/v1/outlets/1/menus`**

Response `200 OK` (cuplikan menu tersedia & menu habis):

```json
{
  "success": true,
  "message": "Katalog menu outlet berhasil dimuat",
  "meta": { "server_time": "2026-11-23T08:03:00+07:00" },
  "data": {
    "outlet": {
      "id": 1,
      "code": "OUT-01",
      "name": "KopiKita Sudirman Plaza",
      "is_open_now": true
    },
    "menus": [
      {
        "id": 1,
        "code": "MN-01",
        "name": "Es Kopi Susu Gula Aren",
        "description": "Espresso house blend, susu segar, dan gula aren organik.",
        "base_price": 22000,
        "image_url": "/storage/menus/mn-01.jpg",
        "is_available": true,
        "category": {
          "id": 1,
          "slug": "kopi-susu",
          "name": "Kopi Susu",
          "icon": "coffee"
        }
      },
      {
        "id": 10,
        "code": "MN-10",
        "name": "Butter Croissant",
        "description": "Pastry renyah berlapis dengan mentega Prancis panggang hangat.",
        "base_price": 22000,
        "image_url": "/storage/menus/mn-10.jpg",
        "is_available": false,
        "category": {
          "id": 4,
          "slug": "roti-camilan",
          "name": "Roti & Camilan",
          "icon": "croissant"
        }
      }
    ]
  }
}
```

**4. `POST /api/v1/orders` (Buat Pesanan Pre-Order)**

Request:

```json
{
  "outlet_id": 1,
  "customer_note": "Es sedikit untuk kopi susu",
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
  "meta": { "server_time": "2026-11-23T08:05:12+07:00" },
  "data": {
    "id": 104,
    "outlet": { "id": 1, "code": "OUT-01", "name": "KopiKita Sudirman Plaza" },
    "pickup_code": "K7P9M2",
    "pickup_date": "2026-11-23",
    "status": "MENUNGGU",
    "total_amount": 72000,
    "customer_note": "Es sedikit untuk kopi susu",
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

**5. `POST /api/v1/orders/104/cancel` (Pembatalan oleh Pelanggan)**

Request:

```json
{
  "cancel_reason": "Salah pilih outlet"
}
```

Response `200 OK` (saat status masih `MENUNGGU`):

```json
{
  "success": true,
  "message": "Pesanan berhasil dibatalkan",
  "meta": { "server_time": "2026-11-23T08:06:05+07:00" },
  "data": {
    "id": 104,
    "pickup_code": "K7P9M2",
    "status": "DIBATALKAN",
    "cancel_reason": "Salah pilih outlet",
    "cancelled_at": "2026-11-23T08:06:05+07:00"
  }
}
```

Response Error `422 Unprocessable Entity` (jika sudah `DIPROSES` atau lebih lanjut):

```json
{
  "success": false,
  "error": {
    "code": "ORDER_CANNOT_BE_CANCELLED",
    "message": "Pesanan sudah DIPROSES oleh barista dan tidak dapat dibatalkan.",
    "details": {
      "current_status": "DIPROSES",
      "allowed_status_for_cancel": "MENUNGGU"
    }
  }
}
```

**6. `GET /api/v1/admin/outlets/1/orders?status=MENUNGGU` (Layar Barista)**

Response `200 OK`:

```json
{
  "success": true,
  "message": "Daftar antrean pesanan berhasil dimuat",
  "meta": { "server_time": "2026-11-23T08:06:30+07:00" },
  "data": [
    {
      "id": 104,
      "pickup_code": "K7P9M2",
      "pickup_date": "2026-11-23",
      "status": "MENUNGGU",
      "total_amount": 72000,
      "customer_note": "Es sedikit untuk kopi susu",
      "created_at": "2026-11-23T08:05:12+07:00",
      "customer": {
        "id": 15,
        "name": "Rina Pratiwi",
        "phone_number": "081234567890"
      },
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
  ]
}
```

**7. `PATCH /api/v1/admin/outlets/1/orders/104/status` (Ubah Status oleh Barista)**

Request:

```json
{
  "status": "DIPROSES"
}
```

Response `200 OK`:

```json
{
  "success": true,
  "message": "Status pesanan berhasil diperbarui",
  "data": { "...objek OrderResource..." }
}
```

Response Error `422 Unprocessable Entity` (contoh melompat `MENUNGGU` → `SELESAI`):

```json
{
  "success": false,
  "error": {
    "code": "INVALID_STATUS_TRANSITION",
    "message": "Transisi status dari MENUNGGU ke SELESAI tidak diizinkan.",
    "details": {
      "current_status": "MENUNGGU",
      "requested_status": "SELESAI",
      "allowed_next_statuses": ["DIPROSES", "DIBATALKAN"]
    }
  }
}
```

**8. `PATCH /api/v1/admin/outlets/1/menus/10/availability` (Toggle Stok Habis)**

Request:

```json
{
  "is_available": false
}
```

Response `200 OK`:

```json
{
  "success": true,
  "message": "Ketersediaan menu diperbarui",
  "meta": { "server_time": "2026-11-23T08:08:00+07:00" },
  "data": {
    "outlet_id": 1,
    "menu_id": 10,
    "menu_name": "Butter Croissant",
    "is_available": false
  }
}
```

**9. `GET /api/v1/categories` (Daftar Kategori & Ikon)**

Response `200 OK`:

```json
{
  "success": true,
  "message": "Daftar kategori berhasil dimuat",
  "meta": { "server_time": "2026-11-23T08:02:30+07:00" },
  "data": [
    {
      "id": 1,
      "slug": "kopi-susu",
      "name": "Kopi Susu",
      "icon": "coffee",
      "sort_order": 1
    },
    {
      "id": 2,
      "slug": "kopi-klasik",
      "name": "Kopi Klasik",
      "icon": "coffee",
      "sort_order": 2
    },
    {
      "id": 3,
      "slug": "non-kopi",
      "name": "Non-Kopi",
      "icon": "cup-soda",
      "sort_order": 3
    },
    {
      "id": 4,
      "slug": "roti-camilan",
      "name": "Roti & Camilan",
      "icon": "croissant",
      "sort_order": 4
    }
  ]
}
```

**10. Reset Password via OTP Email (2 langkah)**

a. `POST /api/v1/auth/forgot-password` — Request: `{ "email": "rina.pratiwi@perkantoran.id" }`. Respons `200 OK` selalu sama untuk email terdaftar maupun tidak:

```json
{
  "success": true,
  "message": "Jika email terdaftar, kode OTP telah dikirim.",
  "meta": { "server_time": "2026-11-25T08:10:00+07:00" },
  "data": { "expires_in": 600, "resend_after": 60 }
}
```

b. `POST /api/v1/auth/reset-password` — Request:

```json
{
  "email": "rina.pratiwi@perkantoran.id",
  "otp": "482913",
  "password": "PasswordBaru123!",
  "password_confirmation": "PasswordBaru123!"
}
```

Respons `200 OK` dengan `data: null`; password diganti, record OTP dihapus, semua token Sanctum user dicabut.

Error `422 OTP_INVALID` (OTP salah/tidak ada), `422 OTP_EXPIRED`, `422 OTP_ATTEMPTS_EXCEEDED`, `422 VALIDATION_ERROR`, atau `429 TOO_MANY_REQUESTS`:

```json
{
  "success": false,
  "error": {
    "code": "TOO_MANY_REQUESTS",
    "message": "Terlalu banyak percobaan. Coba lagi dalam 45 detik.",
    "details": { "retry_after_seconds": 45 }
  }
}
```

**11. `GET /api/v1/admin/orders/history?status=SELESAI,DIBATALKAN&date_from=2026-11-01&date_to=2026-11-25&page=1&per_page=15`**

Admin tanpa `outlet_id` melihat semua outlet. Barista OUT-01 yang mengirim `outlet_id=2` mendapat `403 OUTLET_MISMATCH`.

Response `200 OK` (cuplikan):

```json
{
  "success": true,
  "message": "Riwayat pesanan berhasil dimuat",
  "meta": {
    "server_time": "2026-11-25T09:00:00+07:00",
    "pagination": {
      "current_page": 1,
      "per_page": 15,
      "total": 128,
      "last_page": 9
    }
  },
  "data": [
    {
      "id": 104,
      "pickup_code": "K7P9M2",
      "pickup_date": "2026-11-23",
      "status": "SELESAI",
      "total_amount": 72000,
      "outlet": {
        "id": 1,
        "code": "OUT-01",
        "name": "KopiKita Sudirman Plaza"
      },
      "customer": {
        "id": 15,
        "name": "Rina Pratiwi",
        "phone_number": "081234567890"
      },
      "items": [
        {
          "menu_id": 1,
          "menu_name_snapshot": "Es Kopi Susu Gula Aren",
          "unit_price_snapshot": 22000,
          "quantity": 2,
          "subtotal": 44000
        }
      ],
      "created_at": "2026-11-23T08:05:12+07:00"
    }
  ]
}
```

**12. `POST /api/v1/admin/users` (Admin membuat Barista)**

Request:

```json
{
  "name": "Sari Wulandari",
  "email": "sari@kopikita.test",
  "phone_number": "081298765432",
  "password": "BaristaPass123",
  "outlet_id": 1
}
```

Response `201 Created`:

```json
{
  "success": true,
  "message": "Akun barista berhasil dibuat",
  "meta": { "server_time": "2026-11-25T09:05:00+07:00" },
  "data": {
    "id": 21,
    "name": "Sari Wulandari",
    "email": "sari@kopikita.test",
    "phone_number": "081298765432",
    "profile_photo_url": null,
    "role": "barista",
    "outlet_id": 1,
    "is_active": true,
    "outlet": { "id": 1, "code": "OUT-01", "name": "KopiKita Sudirman Plaza" },
    "created_at": "2026-11-25T09:05:00+07:00"
  }
}
```

`PUT`/`DELETE /api/v1/admin/users/{id}` pada akun `customer` mengembalikan `403 USER_NOT_MANAGEABLE`.

**13. `DELETE /api/v1/admin/outlets/3` (Outlet Masih Dipakai)**

Response Error `422 Unprocessable Entity`:

```json
{
  "success": false,
  "error": {
    "code": "OUTLET_IN_USE",
    "message": "Outlet masih memiliki pesanan aktif atau staf aktif.",
    "details": { "active_orders": 2, "active_staff": 1 }
  }
}
```

**14. Manajemen Device Token FCM (`POST` & `DELETE /api/v1/device-tokens`, khusus `customer`)**

a. `POST /api/v1/device-tokens` — Request:

```json
{
  "token": "fcm_eXaMpLeToKeN9876543210",
  "platform": "android"
}
```

Response `200 OK`:

```json
{
  "success": true,
  "message": "Device token berhasil didaftarkan",
  "meta": { "server_time": "2026-11-27T08:15:00+07:00" },
  "data": {
    "id": 1,
    "platform": "android",
    "last_used_at": "2026-11-27T08:15:00+07:00"
  }
}
```

b. `DELETE /api/v1/device-tokens` — Request `{ "token": "fcm_eXaMpLeToKeN9876543210" }` → Response `200 OK` dengan `data: null` (idempoten).

### 3.4 Kamus Kode HTTP & Error Code Bisnis

| HTTP Status | error.code                    | Kondisi Pemicu                                                                          | Contoh Penanganan di Klien                                                         |
| ----------- | ----------------------------- | --------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------- |
| 401         | UNAUTHENTICATED               | Token Sanctum tidak ada, kedaluwarsa, atau dicabut.                                     | Arahkan ulang ke layar Login.                                                      |
| 403         | FORBIDDEN                     | Peran tidak berwenang (mis. `customer` memanggil `/admin/*`).                           | Tampilkan pesan akses ditolak.                                                     |
| 403         | OUTLET_MISMATCH               | Barista mencoba melihat/mengubah pesanan atau stok milik outlet lain.                   | Kunci UI barista pada outlet penugasan.                                            |
| 404         | RESOURCE_NOT_FOUND            | ID pesanan, outlet, atau menu tidak ditemukan.                                          | Tampilkan empty state / muat ulang daftar.                                         |
| 409         | ORDER_STATUS_CONFLICT         | Race condition: status pesanan baru saja berubah saat aksi dikirim.                     | Muat ulang status pesanan terbaru dan beri tahu pengguna.                          |
| 422         | VALIDATION_ERROR              | Format email/nomor HP/field wajib tidak valid.                                          | Sorot field form yang bermasalah.                                                  |
| 422         | OUTLET_CLOSED                 | `POST /orders` dilakukan di luar `07:00:00`–`17:00:00` WIB (BR-07).                     | Tampilkan banner jam operasional; pertahankan isi keranjang.                       |
| 422         | MENU_UNAVAILABLE              | Satu/lebih menu di keranjang ditandai "Habis" (BR-04).                                  | Tandai item habis pada layar keranjang agar dihapus pelanggan.                     |
| 422         | MAX_QUANTITY_EXCEEDED         | Jumlah untuk salah satu `menu_id` (setelah agregasi duplikat) `< 1` atau `> 5` (BR-03). | Tampilkan peringatan batas maks 5 porsi per menu.                                  |
| 422         | PHONE_NUMBER_REQUIRED         | Pelanggan memesan tanpa `phone_number` pada profilnya.                                  | Arahkan melengkapi nomor HP di Pengaturan.                                         |
| 422         | ACTIVE_ORDER_LIMIT_REACHED    | Pelanggan sudah punya 3 pesanan aktif (`MENUNGGU`/`DIPROSES`/`SIAP_DIAMBIL`).            | Arahkan menyelesaikan/membatalkan pesanan aktif lebih dulu.                        |
| 422         | PICKUP_DATE_INVALID           | `pickup_date` yang dikirim bukan tanggal hari ini (WIB) (BR-06).                        | Kirim tanpa `pickup_date` (default hari ini) atau pakai tanggal hari ini.          |
| 422         | INVALID_STATUS_TRANSITION     | Percobaan melompat status, mundur status, atau mengubah status final (BR-02).           | Muat ulang papan antrean dan kunci aksi ke transisi sah.                           |
| 422         | ORDER_CANNOT_BE_CANCELLED     | Pembatalan saat status sudah `DIPROSES`, `SIAP_DIAMBIL`, atau `SELESAI` (BR-01).        | Sembunyikan tombol batal dan refresh status.                                       |
| 500         | PICKUP_CODE_EXHAUSTED         | Gagal membuat kode unik 6 karakter setelah batas retry (BR-06).                         | Tampilkan opsi coba lagi.                                                          |
| 429         | TOO_MANY_REQUESTS             | Melewati rate limit login, OTP, reset/ganti password, atau unggah foto (BR-09).         | Nonaktifkan tombol dan tampilkan hitung mundur dari `details.retry_after_seconds`. |
| 422         | OTP_INVALID                   | OTP salah atau tidak ada OTP aktif untuk email tersebut (BR-09).                        | Tampilkan error pada kolom OTP; izinkan input ulang.                               |
| 422         | OTP_EXPIRED                   | OTP lewat 10 menit (BR-09).                                                             | Arahkan meminta OTP baru.                                                          |
| 422         | OTP_ATTEMPTS_EXCEEDED         | OTP salah 5 kali; OTP hangus (BR-09).                                                   | Arahkan meminta OTP baru.                                                          |
| 422         | CURRENT_PASSWORD_INVALID      | Password lama salah saat ganti password.                                                | Sorot kolom password lama.                                                         |
| 403         | USER_NOT_MANAGEABLE           | Admin mengubah/menghapus akun `customer` (BR-08).                                       | Sembunyikan aksi ubah/hapus pada daftar pelanggan.                                 |
| 422         | OUTLET_IN_USE                 | Hapus outlet yang masih punya pesanan aktif atau staf aktif (BR-08).                    | Tampilkan jumlah `active_orders` dan `active_staff` penghalang.                    |
| 422         | CATEGORY_IN_USE               | Hapus kategori yang masih dipakai menu aktif (BR-08).                                   | Minta Admin memindahkan/menghapus menu terlebih dulu.                              |

Contoh Payload Error Bisnis:

```json
// 422 OUTLET_CLOSED
{
  "success": false,
  "error": {
    "code": "OUTLET_CLOSED",
    "message": "Outlet tutup. Pemesanan hanya diterima pukul 07.00–17.00 WIB.",
    "details": {
      "server_time": "2026-11-23T17:00:01+07:00",
      "open_time": "07:00:00",
      "close_time": "17:00:00"
    }
  }
}

// 422 MENU_UNAVAILABLE
{
  "success": false,
  "error": {
    "code": "MENU_UNAVAILABLE",
    "message": "Sebagian menu pada pesanan Anda sedang habis di outlet ini.",
    "details": {
      "unavailable_menus": [
        { "menu_id": 10, "name": "Butter Croissant" }
      ]
    }
  }
}

// 422 MAX_QUANTITY_EXCEEDED
{
  "success": false,
  "error": {
    "code": "MAX_QUANTITY_EXCEEDED",
    "message": "Maksimal 5 porsi per menu dalam satu pesanan.",
    "details": {
      "violations": [
        { "menu_id": 1, "requested_quantity": 6, "max_allowed": 5 }
      ]
    }
  }
}
```

### 3.5 Alur Reset Password via OTP Email & Rate Limiting (BR-09)

```mermaid
sequenceDiagram
    autonumber
    actor U as Pengguna (Flutter / React)
    participant API as Laravel API
    participant DB as MySQL
    participant Q as Queue Worker
    participant M as SMTP Email
    U->>API: POST /auth/forgot-password (email)
    API->>API: Cek rate limit (IP dan email)
    API->>DB: Upsert OTP ter-hash, berlaku 10 menit (ganti OTP lama)
    API-->>U: 200 pesan generik (tanpa membocorkan akun)
    API--)Q: Mail queue: kirim OTP
    Q->>M: Kirim email OTP
    M--)U: Email berisi OTP 6 digit
    U->>API: POST /auth/reset-password (email, otp, password, password_confirmation)
    API->>API: Validasi format password (gagal format tidak memakan percobaan OTP)
    API->>DB: Cocokkan hash OTP, hitung percobaan, cek kedaluwarsa
    API->>DB: Set password, hapus OTP, cabut semua token & hapus device token
    API-->>U: 200 OK
```

**Rate limiter (Laravel `RateLimiter::for`)**

| Nama limiter    | Endpoint                   | Batas                      | Kunci            |
| --------------- | -------------------------- | -------------------------- | ---------------- |
| login           | POST /auth/login           | 10/menit                   | IP               |
| forgot-password | POST /auth/forgot-password | 5/menit; 1/60 detik; 5/jam | IP; email; email |
| reset-password  | POST /auth/reset-password  | 5/menit                    | IP + email       |
| change-password | PUT /profile/password      | 5/menit                    | user_id          |
| profile-photo   | POST /profile/photo        | 10/menit                   | user_id          |

```php
RateLimiter::for('forgot-password', fn (Request $r) => [
    Limit::perMinute(5)->by('ip:'.$r->ip()),
    Limit::perMinute(1)->by('email-min:'.Str::lower((string) $r->input('email'))),
    Limit::perHour(5)->by('email-hour:'.Str::lower((string) $r->input('email'))),
]);
```

Handler `ThrottleRequestsException` dipetakan ke envelope `429 TOO_MANY_REQUESTS` dengan `details.retry_after_seconds` dan header `Retry-After`. Kunci limiter berbasis email dipakai tanpa memeriksa apakah email terdaftar sehingga perilakunya identik untuk semua email. Urutan validasi `reset-password`: format password → keberadaan OTP (`OTP_INVALID` seragam) → kedaluwarsa → `Hash::check`; counter `attempts` hanya bertambah saat OTP salah. Baris `password_reset_otps` yang kedaluwarsa dibersihkan oleh scheduler harian.

### 3.6 Push Notification Otomatis Mobile (FCM HTTP v1 API, BR-10)

```mermaid
sequenceDiagram
    autonumber
    actor B as Barista
    participant API as Laravel API
    participant DB as MySQL
    participant Q as Queue Worker
    participant FCM as FCM HTTP v1 API
    actor C as Pelanggan (Flutter)
    B->>API: PATCH .../orders/{id}/status (SIAP_DIAMBIL atau DIBATALKAN)
    API->>DB: BEGIN, lockForUpdate, update status, tulis log, COMMIT
    API-->>B: 200 OK
    API--)Q: Dispatch SendOrderStatusPush setelah commit (tepat sekali per event)
    Q->>DB: Baca order + items snapshot + outlet + user_device_tokens pelanggan
    alt Pelanggan punya device token
        loop Untuk setiap device token aktif
            Q->>FCM: POST /v1/projects/{project_id}/messages:send (Bearer OAuth2)
            alt HTTP 200 OK
                FCM--)C: Push notification (heads-up / tap deep-link order_id)
            else 404 UNREGISTERED / token invalid
                Q->>DB: Hapus baris token dari user_device_tokens (tanpa retry)
            else Error transien 5xx / timeout
                Q->>Q: Retry (maks 3, backoff 30/120/300)
                Q->>DB: Setelah retry habis: tercatat di failed_jobs
            end
        end
    else Tidak punya device token
        Q->>Q: Skip + log info (tanpa retry)
    end
```

**Konfigurasi**

```php
// config/services.php
'fcm' => [
    'enabled'          => env('FCM_ENABLED', false),
    'project_id'       => env('FCM_PROJECT_ID'),
    'credentials_path' => env('FCM_CREDENTIALS_PATH'),
    'base_url'         => env('FCM_BASE_URL', 'https://fcm.googleapis.com'),
],
```

**Klien HTTP (`FcmClient`).** Menggunakan **FCM HTTP v1 API** (`POST {FCM_BASE_URL}/v1/projects/{project_id}/messages:send`). Token akses OAuth2 (`https://www.googleapis.com/auth/firebase.messaging`) diperoleh dari kredensial Service Account JSON (`FCM_CREDENTIALS_PATH`) melalui JWT assertion RS256 dan di-cache selama ±50 menit (`Cache::remember`).

```php
$response = Http::withToken($accessToken)
    ->timeout(15)
    ->post(
        rtrim((string) config('services.fcm.base_url'), '/').'/v1/projects/'.config('services.fcm.project_id').'/messages:send',
        ['message' => $messagePayload]
    );
```

Klasifikasi hasil per token:
- **Sukses (`200 OK`):** pengiriman selesai.
- **Token kedaluwarsa/tidak terdaftar (`404` dengan error `UNREGISTERED`, atau `400` dengan token invalid):** hapus token dari `user_device_tokens` segera tanpa retry.
- **Kegagalan transien (`429`, `500`, `503`, atau timeout/connection exception):** lempar exception agar job di-retry.

**Job & pemicu**

```php
// Di OrderService::transitionStatusByStaff, setelah commit untuk DIPROSES -> SIAP_DIAMBIL
// atau MENUNGGU -> DIBATALKAN (hanya pemicu oleh barista/admin, bukan cancelByCustomer)
if (in_array($nextStatus, [Order::STATUS_SIAP_DIAMBIL, Order::STATUS_DIBATALKAN], true)) {
    SendOrderStatusPush::dispatch($order->id, $nextStatus)->afterCommit();
}

class SendOrderStatusPush implements ShouldQueue
{
    public int $tries = 3;
    public array $backoff = [30, 120, 300];
    public int $timeout = 30;
    // handle(): baca order + items snapshot + outlet + user_device_tokens
    //           -> bila token kosong: log info & return (tanpa retry)
    //           -> loop kirim ke tiap token; UNREGISTERED -> delete token; error transien -> throw untuk retry
    // failed(): job masuk failed_jobs (payload memuat order_id & targetStatus)
}
```

**Idempotensi tanpa tabel log.** Transisi `DIPROSES → SIAP_DIAMBIL` dan `MENUNGGU → DIBATALKAN` saling eksklusif dan masing-masing hanya dapat sukses sekali seumur hidup pesanan (state machine + `lockForUpdate`), sementara `afterCommit()` mencegah dispatch untuk transaksi yang rollback — job ter-dispatch tepat satu kali per event pada pesanan. Retry job hanya terjadi pada kegagalan transien. Jendela duplikat sempit (worker crash di antara kirim sukses dan penyelesaian job) diterima sebagai risiko best-effort; pastikan `retry_after` queue > timeout job (default `90` > `30`, aman).

**Payload FCM (`SIAP_DIAMBIL` & `DIBATALKAN` oleh staf):**

- **`SIAP_DIAMBIL` (`ORDER_READY`):**
  - `notification.title`: `Pesanan {pickup_code} Siap Diambil!`
  - `notification.body`: `{outlet_name} · {ringkasan_item} · Total Rp {total_amount} (bayar di kasir)` (`{ringkasan_item}` dari snapshot BR-05, mis. `2× Es Kopi Susu Gula Aren, 1× Smoked Beef & Cheese Sandwich`; `{total_amount}` = `number_format($order->total_amount, 0, ',', '.')` → `72.000`).
  - `data`: `{"type":"ORDER_READY","order_id":"104","pickup_code":"K7P9M2","status":"SIAP_DIAMBIL","outlet_name":"KopiKita Sudirman Plaza"}` (seluruh nilai `data` bertipe `string` sesuai syarat FCM HTTP v1).
- **`DIBATALKAN` oleh staf (`ORDER_CANCELLED`):**
  - `notification.title`: `Pesanan {pickup_code} Dibatalkan`
  - `notification.body`: `{outlet_name}: {cancel_reason}`
  - `data`: `{"type":"ORDER_CANCELLED","order_id":"104","pickup_code":"K7P9M2","status":"DIBATALKAN","outlet_name":"KopiKita Sudirman Plaza","cancel_reason":"..."}`
- **`android`:** `{"priority":"HIGH","notification":{"channel_id":"kopikita_orders"}}`.

**Penanganan di Aplikasi Mobile (Flutter):**
- Paket: `firebase_core`, `firebase_messaging`, dan `flutter_local_notifications` (target MVP Android terlebih dahulu; APNs iOS pasca-MVP).
- Meminta izin notifikasi OS setelah login berhasil; mendengarkan `FirebaseMessaging.instance.onTokenRefresh` untuk selalu meng-upsert token terbaru via `POST /api/v1/device-tokens`.
- Saat **foreground** (`FirebaseMessaging.onMessage`), tampilkan heads-up local notification pada channel `kopikita_orders` (`Importance.max`) dan panggil refresh pesanan aktif pada `OrderController`.
- Saat notifikasi **diketuk** (`onMessageOpenedApp` maupun `getInitialMessage` dari kondisi terminated), baca `message.data['order_id']` dan navigasikan langsung ke `OrderTicketScreen` untuk pesanan tersebut.

**Operasional:** jalankan `php artisan queue:work` (Supervisor di produksi); set `FCM_ENABLED=false` di lokal/CI dan gunakan `Http::fake()` pada test; pantau kegagalan via `php artisan queue:failed` / tabel `failed_jobs` (tidak ada tabel log khusus).

## 4. Diagram Status Pesanan (Transisi yang Boleh & yang Ditolak)

### 4.1 Diagram Alur Sah (`stateDiagram-v2`)

```mermaid
stateDiagram-v2
    [*] --> MENUNGGU: Pesanan dibuat saat 07.00-17.00 WIB
    MENUNGGU --> DIPROSES: Barista mulai memproses
    MENUNGGU --> DIBATALKAN: Pelanggan atau barista membatalkan
    DIPROSES --> SIAP_DIAMBIL: Barista selesai menyiapkan
    SIAP_DIAMBIL --> SELESAI: Diserahkan dengan kode 6 karakter
    SELESAI --> [*]
    DIBATALKAN --> [*]
```

### 4.2 Perbandingan Visual Transisi Boleh vs Ditolak (`flowchart LR`)

Garis solid (`-->`) menunjukkan 4 transisi sah; garis putus-putus (`-.->`) menunjukkan transisi yang ditolak oleh sistem (BR-01, BR-02).

```mermaid
flowchart LR
    M["MENUNGGU"] -->|"BOLEH (Barista/Admin)"| P["DIPROSES"]
    P -->|"BOLEH (Barista/Admin)"| S["SIAP_DIAMBIL"]
    S -->|"BOLEH (Barista/Admin)"| F["SELESAI (Final)"]
    M -->|"BOLEH (Pelanggan/Barista)"| C["DIBATALKAN (Final)"]
    M -.->|"DITOLAK (Lompat)"| S
    M -.->|"DITOLAK (Lompat)"| F
    P -.->|"DITOLAK (Mundur)"| M
    P -.->|"DITOLAK (Batal setelah proses)"| C
    S -.->|"DITOLAK (Mundur)"| P
    F -.->|"DITOLAK (Status final)"| P
    C -.->|"DITOLAK (Status final)"| M
```

### 4.3 Matriks Lengkap 5×5 Transisi Status Pesanan

| Status Awal  | Status Tujuan | Keputusan | Aktor Berwenang                                     | Respons API / Kode Error                      |
| ------------ | ------------- | --------- | --------------------------------------------------- | --------------------------------------------- |
| MENUNGGU     | MENUNGGU      | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION                 |
| MENUNGGU     | DIPROSES      | BOLEH     | barista (outlet terkait), admin                     | 200 OK                                        |
| MENUNGGU     | SIAP_DIAMBIL  | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (lompat status) |
| MENUNGGU     | SELESAI       | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (lompat status) |
| MENUNGGU     | DIBATALKAN    | BOLEH     | customer (pemilik), barista (outlet terkait), admin | 200 OK                                        |
| DIPROSES     | MENUNGGU      | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (mundur status) |
| DIPROSES     | DIPROSES      | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION                 |
| DIPROSES     | SIAP_DIAMBIL  | BOLEH     | barista (outlet terkait), admin                     | 200 OK                                        |
| DIPROSES     | SELESAI       | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (lompat status) |
| DIPROSES     | DIBATALKAN    | DITOLAK   | —                                                   | 422 ORDER_CANNOT_BE_CANCELLED (BR-01)         |
| SIAP_DIAMBIL | MENUNGGU      | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (mundur status) |
| SIAP_DIAMBIL | DIPROSES      | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (mundur status) |
| SIAP_DIAMBIL | SIAP_DIAMBIL  | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION                 |
| SIAP_DIAMBIL | SELESAI       | BOLEH     | barista (outlet terkait), admin                     | 200 OK                                        |
| SIAP_DIAMBIL | DIBATALKAN    | DITOLAK   | —                                                   | 422 ORDER_CANNOT_BE_CANCELLED (BR-01)         |
| SELESAI      | MENUNGGU      | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (status final)  |
| SELESAI      | DIPROSES      | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (status final)  |
| SELESAI      | SIAP_DIAMBIL  | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (status final)  |
| SELESAI      | SELESAI       | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (status final)  |
| SELESAI      | DIBATALKAN    | DITOLAK   | —                                                   | 422 ORDER_CANNOT_BE_CANCELLED (status final)  |
| DIBATALKAN   | MENUNGGU      | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (status final)  |
| DIBATALKAN   | DIPROSES      | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (status final)  |
| DIBATALKAN   | SIAP_DIAMBIL  | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (status final)  |
| DIBATALKAN   | SELESAI       | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (status final)  |
| DIBATALKAN   | DIBATALKAN    | DITOLAK   | —                                                   | 422 INVALID_STATUS_TRANSITION (status final)  |

> [!NOTE]
> Hanya transisi `DIPROSES` → `SIAP_DIAMBIL` dan `MENUNGGU` → `DIBATALKAN` **oleh staf** (`barista`/`admin`) yang memicu push notification FCM (BR-10, lihat 3.6). Transisi lain (`MENUNGGU` → `DIPROSES`, `SIAP_DIAMBIL` → `SELESAI`, serta pembatalan mandiri pelanggan via `POST /orders/{id}/cancel`) tidak mengirim push notification.

### 4.4 Penanganan Konkurensi (Race Condition)

Untuk mencegah konflik ketika pelanggan membatalkan pesanan pada milidetik yang sama dengan barista memproses pesanan (`MENUNGGU` → `DIBATALKAN` vs `MENUNGGU` → `DIPROSES`):

- Seluruh aksi ubah status dan pembatalan dijalankan di dalam `DB::transaction()`.
- Baris pesanan dikunci dengan pessimistic lock: `Order::whereKey($id)->lockForUpdate()->firstOrFail()` (`SELECT ... FOR UPDATE`).
- Transaksi yang lebih dulu mendapatkan kunci memeriksa status terkini (`MENUNGGU`), memperbarui status, dan mencatat `order_status_logs`.
- Transaksi kedua otomatis membaca status terbaru setelah kunci dilepas, lalu gagal validasi transisi dengan HTTP `409 ORDER_STATUS_CONFLICT` atau `422 ORDER_CANNOT_BE_CANCELLED`.
- Untuk transisi ke `SIAP_DIAMBIL` atau `DIBATALKAN` oleh staf, job push notification FCM didispatch dengan `afterCommit()` sehingga notifikasi tidak pernah terkirim untuk transaksi yang di-rollback.

## 5. Breakdown Task (GitHub Issues)

### 5.1 Konvensi Label & Assignee Tim

| Label GitHub | Warna Rekomendasi | Cakupan Pekerjaan                                                      | Placeholder Assignee |
| ------------ | ----------------- | ---------------------------------------------------------------------- | -------------------- |
| API          | #254DD1           | Laravel API, migrasi & seeder MySQL, OpenAPI & Mock API, Feature Tests | @backend-dev         |
| frontend     | #FF7F43           | Dashboard Web Barista & Admin (React + `design/tokens.css`)            | @frontend-dev        |
| mobile       | #115E3B           | Aplikasi Mobile Pelanggan (Flutter + Tema Light/Dark `DESIGN.md`)      | @mobile-dev          |

> [!TIP]
> Ganti placeholder assignee (`@backend-dev`, `@frontend-dev`, `@mobile-dev`) dengan username GitHub anggota tim sebenarnya saat memindahkan daftar issue di bawah ke tab GitHub Issues.

### 5.2 Ringkasan 27 GitHub Issues

| Kode   | Judul Issue                                                                                              | Label    | Assignee      | Dependensi    |
| ------ | -------------------------------------------------------------------------------------------------------- | -------- | ------------- | ------------- |
| API-01 | Setup Laravel API, Migrasi MySQL 10 Tabel & Seeder (3 Outlet, 4 Kategori, 12 Menu)                       | API      | @backend-dev  | —             |
| API-02 | Spesifikasi OpenAPI 3.0 (40 Endpoint) & Mock API dengan Seed Fixture & Simulasi Error                    | API      | @backend-dev  | —             |
| API-03 | Autentikasi Laravel Sanctum (`phone_number` Wajib Pelanggan) & Middleware RBAC                    | API      | @backend-dev  | API-01     |
| API-04 | Endpoint Katalog Outlet/Menu, Toggle Stok per Outlet (BR-04) & CRUD Menu Admin (BR-05)            | API      | @backend-dev  | API-03     |
| API-05 | Endpoint Buat Pesanan & Pembatalan Pelanggan (BR-01, BR-03–BR-07)                                 | API      | @backend-dev  | API-04     |
| API-06 | Endpoint Antrean Barista FIFO (+ Kontak HP), State Machine (PATCH) & Feature Tests 7 Aturan       | API      | @backend-dev  | API-05     |
| FE-01  | Setup Proyek React, Integrasi `design/tokens.css`, Lucide Icons & Login Staf                      | frontend | @frontend-dev | API-02     |
| FE-02  | Layar Antrean Pesanan Masuk per Outlet (FIFO 3 Kolom, Auto-Refresh 5s, Cari Kode, Kontak HP)      | frontend | @frontend-dev | FE-01      |
| FE-03  | Aksi Ubah Status Terkunci (BR-02), Pembatalan di `MENUNGGU` & Penanganan Konflik                  | frontend | @frontend-dev | FE-02      |
| FE-04  | Halaman Toggle Stok Menu 1-Klik (BR-04) & Manajemen CRUD Menu Admin                               | frontend | @frontend-dev | FE-01      |
| FE-05  | Refactor Arsitektur Berlapis Web (`services` / `store` / `components`)                            | frontend | @frontend-dev | FE-01      |
| MOB-01 | Setup Proyek Flutter, Implementasi Tema Light/Dark, Env Mock API & Auth (Register `phone_number`) | mobile   | @mobile-dev   | API-02     |
| MOB-02 | Layar Pilih 3 Outlet (Status Buka/Tutup BR-07) & Katalog 12 Menu / 4 Kategori (BR-04)             | mobile   | @mobile-dev   | MOB-01     |
| MOB-03 | Manajemen Keranjang (Single-Outlet, Stepper Maks 5 Porsi BR-03, Banner Tutup BR-07)               | mobile   | @mobile-dev   | MOB-02     |
| MOB-04 | Alur Checkout Pre-Order, Penanganan Error Bisnis & Tiket Kode Pengambilan 6 Karakter (BR-06)      | mobile   | @mobile-dev   | MOB-03     |
| MOB-05 | Layar Pantau Status (Polling 5–10s), Riwayat Harga Snapshot (BR-05) & Pembatalan `MENUNGGU`       | mobile   | @mobile-dev   | MOB-04     |
| API-07 | CRUD Outlet & Kategori Admin (Soft Delete, `OUTLET_IN_USE`, `CATEGORY_IN_USE`, BR-08)             | API      | @backend-dev  | API-04     |
| API-08 | CRUD User Admin (Barista CRUD Penuh, Customer Baca Saja, BR-08)                                   | API      | @backend-dev  | API-03     |
| API-09 | Riwayat Pesanan Staf (Admin Semua Outlet, Barista Per Outlet) & Detail + Status Log               | API      | @backend-dev  | API-06     |
| API-10 | Pengaturan Akun: Profil, Foto Profil & Ganti Password                                             | API      | @backend-dev  | API-03     |
| API-11 | Reset Password via OTP Email & Rate Limiting (BR-09)                                              | API      | @backend-dev  | API-03        |
| API-12 | Push Notification Otomatis via FCM HTTP v1 API (`SIAP_DIAMBIL` & `DIBATALKAN` Staf) & Device Token | API      | @backend-dev  | API-06        |
| FE-06  | Master Data Admin: Halaman Outlet, Pengguna (Barista CRUD + Pelanggan Baca Saja) & Kategori       | frontend | @frontend-dev | FE-01         |
| FE-07  | Halaman Riwayat Pesanan (Filter, Paginasi, Detail + Jejak Status)                                 | frontend | @frontend-dev | FE-02         |
| FE-08  | Pengaturan Akun & Lupa Password Staf (OTP Email)                                                  | frontend | @frontend-dev | FE-01         |
| MOB-06 | Pengaturan Akun (Profil, Foto, Password) & Lupa Password Pelanggan (OTP Email)                    | mobile   | @mobile-dev   | MOB-01        |
| MOB-07 | Integrasi Push Notification FCM Mobile (Token Lifecycle, Heads-Up Foreground & Deep-Link Tiket)   | mobile   | @mobile-dev   | MOB-05,API-12 |

### 5.3 Detail Issue & Kriteria Selesai (Acceptance Criteria)

**1. `[API-01]` Setup Laravel API, Migrasi MySQL 10 Tabel & Seeder**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: Tidak ada

Kriteria Selesai:

- [ ] Proyek Laravel API dikonfigurasi pada zona waktu `Asia/Jakarta` dan seluruh **10 tabel** (`outlets`, `users`, `categories`, `menus`, `outlet_menus`, `orders`, `order_items`, `order_status_logs`, `password_reset_otps`, `user_device_tokens`) termigrasi sukses di MySQL InnoDB.
- [ ] Kolom `users.phone_number` (`VARCHAR(20)`), `categories.icon` (`VARCHAR(100)`, `NULLABLE`), `menus.image_url` (`VARCHAR(255)`, `NULLABLE`), `UNIQUE (pickup_date, pickup_code)` pada `orders`, `UNIQUE (outlet_id, menu_id)` pada `outlet_menus`, `UNIQUE (token)` & `INDEX (user_id)` pada `user_device_tokens`, serta `CHECK (quantity BETWEEN 1 AND 5)` pada `order_items` aktif di skema DB.
- [ ] `php artisan migrate:fresh --seed` mengisi tepat **3 outlet**, **4 kategori** (beserta `icon`), **12 menu** (beserta `image_url`), **36 kombinasi** `outlet_menus` (termasuk `MN-10` habis di `OUT-01` dan `MN-07` habis di `OUT-02`), serta 4 akun uji (`customer1` dengan nomor HP, 2 `barista`, 1 `admin`).
- [ ] Kolom revisi 1.1 tersedia: `users.profile_photo_path` (`VARCHAR(255)`, `NULLABLE`), `deleted_at` pada `outlets`/`users`/`categories`. Revisi 1.2–1.3: `password_reset_otps` memakai `email` sebagai PK dengan kolom `otp_hash`, `attempts`, `expires_at`, `last_sent_at` (tanpa `reset_token_*`); tabel `user_device_tokens` tersedia (`id`, `user_id` FK cascade, `token` UK, `platform` enum `android|ios`, `last_used_at`, `timestamps`); tidak ada tabel `whatsapp_notifications`.

**2. `[API-02]` Spesifikasi OpenAPI 3.0 & Mock API Paralel (P0)**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: Tidak ada

Kriteria Selesai:

- [ ] File `openapi.yaml` mencakup seluruh **40 endpoint** v1 lengkap dengan skema envelope sukses/error sesuai Bagian 3.
- [ ] Mock API berjalan lokal (mis. Prism / Mockoon / JSON Server) memuat fixture identik 3 outlet, 4 kategori, dan 12 menu.
- [ ] Mendukung header `X-Mock-Scenario` untuk menyimulasikan error `OUTLET_CLOSED`, `MENU_UNAVAILABLE`, `MAX_QUANTITY_EXCEEDED`, `INVALID_STATUS_TRANSITION`, `ORDER_CANNOT_BE_CANCELLED`, `OTP_INVALID`, dan `TOO_MANY_REQUESTS`.

**3. `[API-03]` Autentikasi Laravel Sanctum & Kontrol Akses RBAC**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: `API-01`

Kriteria Selesai:

- [ ] Endpoint `POST /api/v1/auth/register` memvalidasi dan menyimpan `phone_number` (wajib format nomor HP Indonesia) untuk akun `customer` baru.
- [ ] Endpoint `login`, `logout`, dan `me` berfungsi dengan Bearer Token Sanctum dan menyertakan `meta.server_time`.
- [ ] Middleware/Policy menolak `customer` mengakses `/api/v1/admin/*` (`403 FORBIDDEN`) dan menolak `barista` mengakses data outlet selain `outlet_id` miliknya (`403 OUTLET_MISMATCH`).

**4. `[API-04]` Endpoint Katalog, Toggle Stok per Outlet & CRUD Menu Admin**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: `API-03`

Kriteria Selesai:

- [ ] `GET /api/v1/outlets` hanya menampilkan outlet aktif dan menghitung `is_open_now` berdasarkan waktu server serta `open_time`–`close_time` masing-masing outlet (default `07:00:00–17:00:00 WIB`, BR-07).
- [ ] `GET /api/v1/categories` mengembalikan daftar kategori beserta `icon`, dan `GET /api/v1/outlets/{outletId}/menus` mendukung filter `category_id` dan `search`, serta mengembalikan `image_url` dan `is_available` per outlet (BR-04).
- [ ] `PATCH /api/v1/admin/outlets/{outletId}/menus/{menuId}/availability` mengubah stok 1 outlet tanpa mengubah outlet lain.
- [ ] `POST`, `PUT`, dan `DELETE` (soft delete) pada `/api/v1/admin/menus` (termasuk field gambar `image_url`) hanya dapat diakses `admin`; menambah menu baru otomatis menginisialisasi `outlet_menus` di seluruh outlet aktif, dan mengubah harga menu tidak menyentuh `order_items` lama (BR-05).

**5. `[API-05]` Endpoint Buat Pesanan (`POST /orders`) & Pembatalan Pelanggan**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: `API-04`

Kriteria Selesai:

- [ ] `POST /api/v1/orders` menolak pesanan di luar jam operasional outlet tujuan (default `07:00:00–17:00:00 WIB`, `422 OUTLET_CLOSED`, BR-07).
- [ ] Payload item digabungkan berdasarkan `menu_id` sebelum validasi sehingga duplikasi item > 5 tetap ditolak (`422 MAX_QUANTITY_EXCEEDED`, BR-03).
- [ ] Di dalam `DB::transaction()`, sistem menolak item habis (`422 MENU_UNAVAILABLE`, BR-04), menyalin `menu_name_snapshot` & `unit_price_snapshot` dari DB (BR-05), dan menghasilkan `pickup_code` 6 karakter alfabet bebas-ambigu unik per `pickup_date` dengan mekanisme retry (BR-06).
- [ ] `POST /api/v1/orders` menolak pelanggan tanpa `phone_number` (`422 PHONE_NUMBER_REQUIRED`) dan pelanggan yang sudah punya 3 pesanan aktif (`422 ACTIVE_ORDER_LIMIT_REACHED`).
- [ ] `pickup_date` opsional (default hari ini WIB); nilai selain hari ini ditolak `422 PICKUP_DATE_INVALID`. Bila retry pembuatan `pickup_code` habis, dibalas `500 PICKUP_CODE_EXHAUSTED`.
- [ ] `GET /api/v1/orders`, `GET /api/v1/orders/{id}`, dan `POST /api/v1/orders/{id}/cancel` hanya berlaku untuk pemilik pesanan; pembatalan memakai `lockForUpdate()` dan hanya sukses jika status masih `MENUNGGU` (BR-01).

**6. `[API-06]` Endpoint Antrean Barista, State Machine & Feature Tests 7 Aturan**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: `API-05`

Kriteria Selesai:

- [ ] `GET /api/v1/admin/outlets/{outletId}/orders` mengembalikan daftar terurut FIFO (`created_at ASC` untuk `MENUNGGU`), mendukung filter `status`, `pickup_code`, dan `date=today`, serta menyertakan `customer.name` dan `customer.phone_number`.
- [ ] `PATCH /api/v1/admin/outlets/{outletId}/orders/{id}/status` memakai `lockForUpdate()`, hanya mengizinkan transisi sah sesuai matriks 5×5 (BR-01, BR-02), wajib `cancel_reason` (min 5 karakter) saat `DIBATALKAN`, dan mencatat setiap transisi ke `order_status_logs`.
- [ ] Seluruh 14 skenario uji QA pada `PRD.md` Bagian 10 (`QA-01` s.d. `QA-14`, termasuk batas jam `06:59:59`/`07:00:00`/`17:00:00`/`17:00:01` dan race condition) lulus 100% di PHPUnit/Pest.

**7. `[FE-01]` Setup Proyek React, Token CSS & Autentikasi Staf**
Label: `frontend` · Assignee: `@fella404` · Dependensi: `API-02`

Kriteria Selesai:

- [ ] Proyek React terhubung ke `VITE_API_BASE_URL` (Mock API saat dev) dan mengimpor `design/tokens.css`, Google Fonts (`Outfit`, `Work Sans`, `JetBrains Mono`), serta `lucide-react`.
- [ ] Halaman login memvalidasi kredensial staf (`barista` / `admin`), menyimpan sesi aman, dan menolak akun `customer`.
- [ ] Barista otomatis terkunci ke outlet penugasannya, sedangkan Admin memiliki outlet switcher untuk berpindah antar seluruh outlet aktif (seed: `OUT-01`, `OUT-02`, `OUT-03`).

**8. `[FE-02]` Layar Antrean Pesanan Masuk per Outlet (Order Queue Board)**
Label: `frontend` · Assignee: `@fella404` · Dependensi: `FE-01`

Kriteria Selesai:

- [ ] Papan antrean menampilkan 3 kolom aktif (`MENUNGGU` berurutan FIFO, `DIPROSES`, `SIAP_DIAMBIL`) plus tab `Riwayat Hari Ini` (`SELESAI`, `DIBATALKAN`).
- [ ] Setiap kartu menampilkan kode pengambilan 6 karakter ukuran ≥ `28px` `JetBrains Mono`, item + kuantitas, catatan pelanggan, total `tabular-nums`, dan nama + nomor HP pelanggan (dengan tautan `tel:` / tombol salin 1-klik untuk kontak pembatalan BR-04).
- [ ] Mendukung live search berdasarkan kode pengambilan 6 karakter dan auto-refresh polling setiap 5 detik tanpa memicu layout shift.

**9. `[FE-03]` Aksi Ubah Status Terkunci (State-Locked) & Penanganan Konflik**
Label: `frontend` · Assignee: `@fella404` · Dependensi: `FE-02`

Kriteria Selesai:

- [ ] Kartu `MENUNGGU` hanya menampilkan tombol **Mulai Proses** (`→ DIPROSES`) dan **Batalkan** (`→ DIBATALKAN` dengan dialog konfirmasi); kartu `DIPROSES` hanya menampilkan **Tandai Siap Diambil**; kartu `SIAP_DIAMBIL` hanya menampilkan **Serahkan & Selesai** (BR-02).
- [ ] Jika backend mengembalikan `409 ORDER_STATUS_CONFLICT` atau `422 ORDER_CANNOT_BE_CANCELLED` (mis. pelanggan terlanjur membatalkan), UI menampilkan notifikasi jelas dan langsung menyegarkan daftar antrean.
- [ ] Seluruh kontrol aksi lulus kontras WCAG AA (`#171412` di atas `#FF7F43`, `#FFFFFF` di atas `#254DD1`) di Light Mode maupun Dark Mode.

**10. `[FE-04]` Toggle Stok Menu 1-Klik & Manajemen CRUD Menu Admin**
Label: `frontend` · Assignee: `@fella404` · Dependensi: `FE-01`

Kriteria Selesai:

- [ ] Tab "Stok Menu Outlet" tersedia untuk `barista` dan `admin` untuk mengganti status `Tersedia` / `Habis` per outlet dalam 1 klik (BR-04).
- [ ] Halaman "Master Menu" hanya tampil untuk `admin` dengan fitur tambah, edit harga/deskripsi/gambar (`image_url` beserta pratinjau gambar), dan hapus menu (CRUD kategori lengkap dikerjakan di `FE-06`).
- [ ] Modal edit harga menu menampilkan teks pengingat bahwa perubahan harga tidak mengubah pesanan yang sudah dibuat (BR-05).

**11. `[FE-05]` Refactor Arsitektur Berlapis Web (`services` / `store` / `components`)**
Label: `frontend` · Assignee: `@fella404` · Dependensi: `FE-01`

Latar Belakang: Kode web saat ini mencampur tanggung jawab: pemanggilan API ada di dalam komponen/halaman (mis. `pages/LoginPage.jsx`, `components/AppSidebar.jsx`), di dalam store (`store/orderStore.js`), sementara `store/orderSelectors.js` mencampur logika antrean, aturan transisi status, dan formatter tampilan. Belum ada lapisan khusus untuk API calls.

Kriteria Selesai:

- [ ] Terbentuk 3 lapisan yang jelas: `services/` (seluruh pemanggilan HTTP: `apiClient.js`, `authService.js`, `orderService.js`), `store/` (state UI & logika: `authStore.js`, `orderStore.js`, `orderSelectors.js`), dan `components/` + `pages/` (tampilan yang mengonsumsi store/service).
- [ ] Tidak ada lagi pemanggilan `api.*` (axios) langsung di `components/` maupun `pages/`; seluruh request melewati `services/`.
- [ ] Formatter tampilan (`formatRupiah`, `formatClock`) dipindah keluar dari `store/orderSelectors.js` ke lapisan util, sehingga `orderSelectors.js` hanya menyimpan logika antrean (`groupOrders`, `filterOrders`) dan aturan bisnis (`NEXT_ACTION`, `canCancel`).
- [ ] Folder `lib/` yang lama (bucket ambigu `api.js`, `session.js`, `validateLogin.js`) dibubarkan; helper murni dipindah ke util.
- [ ] Kode mati (mis. `components/queue/OutletSwitcher.jsx` yang tidak diimpor) dihapus.
- [ ] `npm run lint`, `npm test` (`node --test src/store`), dan `npm run build` tetap hijau; perilaku fungsional (login, antrean, aksi status, logout) tidak berubah.

**12. `[MOB-01]` Setup Flutter, Tema `DESIGN.md`, Env Mock API & Auth Pelanggan**
Label: `mobile` · Assignee: `@kim-sana` · Dependensi: `API-02`

Kriteria Selesai:

- [ ] Base URL API dikonfigurasi lewat `--dart-define=API_BASE_URL` agar dapat berpindah mulus dari Mock API ke Laravel API.
- [ ] `ThemeData` Light & Dark Mode + `KopiKitaStatusColors` diimplementasikan persis sesuai nilai hex pada `DESIGN.md` (termasuk `onPrimary: #171412` pada `#FF7F43`) dengan `Outfit`, `Work Sans`, `JetBrains Mono`, dan `phosphor_flutter`.
- [ ] Layar Register mewajibkan input `name`, `email`, `phone_number` (validasi format HP Indonesia), dan `password`; token disimpan di `flutter_secure_storage`.

**13. `[MOB-02]` Layar Pilih 3 Outlet & Katalog Menu per Outlet**
Label: `mobile` · Assignee: `@kim-sana` · Dependensi: `MOB-01`

Kriteria Selesai:

- [ ] Layar pilih outlet menampilkan seluruh outlet aktif (seed awal 3 outlet) dengan indikator status `BUKA` / `TUTUP` berdasar `is_open_now` dari server (BR-07).
- [ ] Layar katalog menampilkan filter tab 4 kategori beserta `icon` masing-masing kategori, kolom pencarian menu, serta daftar menu outlet aktif dengan thumbnail gambar dari `image_url` (fallback ke ikon placeholder `Coffee` bila `null`).
- [ ] Menu berstatus `is_available = false` tampil redup (`opacity: 0.58`) dengan badge "Habis" dan tombol tambah dinonaktifkan (BR-04); seluruh target sentuh minimal `44pt` / `48dp`.

**14. `[MOB-03]` Manajemen Keranjang Belanja & Validasi Batas Porsi**
Label: `mobile` · Assignee: `@kim-sana` · Dependensi: `MOB-02`

Kriteria Selesai:

- [ ] Keranjang menegakkan aturan 1 keranjang = 1 outlet (muncul dialog konfirmasi kosongkan keranjang jika user menambah menu dari outlet berbeda).
- [ ] Stepper kuantitas per menu berhenti di angka `5` dengan umpan balik "Maksimal 5 porsi per menu" (BR-03), serta menyediakan field opsional `customer_note`.
- [ ] Jika outlet tutup (`is_open_now = false`), tampil banner informatif jam buka `07.00–17.00 WIB` dan tombol checkout dinonaktifkan jelas (BR-07).

**15. `[MOB-04]` Checkout Pre-Order & Tiket Kode Pengambilan 6 Karakter**
Label: `mobile` · Assignee: `@kim-sana` · Dependensi: `MOB-03`

Kriteria Selesai:

- [ ] Menekan "Buat Pesanan" memanggil `POST /api/v1/orders`, mengosongkan keranjang saat sukses (`201`), dan membuka layar Tiket Pesanan Aktif.
- [ ] Tiket menampilkan Kode Pengambilan 6 Karakter berukuran `32px` `JetBrains Mono` di atas kartu gelap `#171412` (`DESIGN.md` §6.2) serta rincian item & total `tabular-nums`.
- [ ] Penolakan `OUTLET_CLOSED`, `MENU_UNAVAILABLE`, dan `MAX_QUANTITY_EXCEEDED` ditangani ramah tanpa menghapus item keranjang yang masih valid.

**16. `[MOB-05]` Pantau Status Pesanan, Riwayat Snapshot & Pembatalan**
Label: `mobile` · Assignee: `@kim-sana` · Dependensi: `MOB-04`

Kriteria Selesai:

- [ ] Layar detail pesanan aktif menampilkan stepper visual 4 tahap (`MENUNGGU` → `DIPROSES` → `SIAP_DIAMBIL` → `SELESAI`) dengan polling otomatis tiap 5–10 detik dan pull-to-refresh (berhenti polling saat mencapai status final).
- [ ] Tombol "Batalkan Pesanan" hanya muncul ketika status `MENUNGGU`, menampilkan dialog konfirmasi, dan menangani konflik jika barista baru saja mengubah status menjadi `DIPROSES` (BR-01).
- [ ] Halaman Riwayat Pesanan menampilkan daftar item dan total berdasarkan field `*_snapshot` dan `total_amount` dari API (BR-05).

**17. `[API-07]` CRUD Outlet & Kategori Admin (Soft Delete & Integritas Data)**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: `API-04`

Kriteria Selesai:

- [ ] `GET` (daftar berpaginasi, filter `search` & `is_active`), `GET {id}`, `POST`, `PUT`, `DELETE` pada `/api/v1/admin/outlets` hanya dapat diakses `admin`; `code` unik (termasuk yang sudah dihapus) dan `close_time` wajib setelah `open_time`.
- [ ] `POST` outlet menginisialisasi `outlet_menus` (`is_available = true`) untuk semua menu yang belum dihapus dalam satu transaksi; `DELETE` melakukan soft delete dan ditolak `422 OUTLET_IN_USE` (`details.active_orders`, `details.active_staff`) (BR-08).
- [ ] `is_active = false` menyembunyikan outlet dari `GET /outlets` dan menolak pesanan baru tanpa mengganggu pesanan berjalan; validasi `OUTLET_CLOSED` memakai jam operasional outlet (BR-07).
- [ ] `POST`, `PUT`, `DELETE` pada `/api/v1/admin/categories` hanya untuk `admin`; `slug` dibuat otomatis dari `name` bila kosong; soft delete ditolak `422 CATEGORY_IN_USE` (`details.menu_count`) bila masih ada menu aktif.
- [ ] Skenario `QA-15`, `QA-16`, `QA-17`, dan `QA-20` pada `PRD.md` Bagian 10 lulus.

**18. `[API-08]` CRUD User Admin (Barista Penuh, Customer Baca Saja)**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: `API-03`

Kriteria Selesai:

- [ ] `GET /api/v1/admin/users` (filter `role`, `outlet_id`, `is_active`, `search`, paginasi) dan `GET /api/v1/admin/users/{id}` menampilkan `barista` dan `customer`; akun `admin` tidak tampil (`404` pada detail).
- [ ] `POST /api/v1/admin/users` hanya membuat `barista` dengan `outlet_id` wajib dan valid (outlet aktif); `role` selain `barista` ditolak `422 VALIDATION_ERROR`.
- [ ] `PUT`/`DELETE` pada akun `customer` ditolak `403 USER_NOT_MANAGEABLE`; `DELETE` barista berupa soft delete dan `order_status_logs` lama tetap utuh.
- [ ] Seluruh token barista dicabut saat `password` diganti, `is_active` menjadi `false`, `outlet_id` berubah, atau akun dihapus.
- [ ] Skenario `QA-17`, `QA-18`, dan `QA-19` lulus.

**19. `[API-09]` Riwayat Pesanan Staf (Admin Semua Outlet, Barista Per Outlet)**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: `API-06`

Kriteria Selesai:

- [ ] `GET /api/v1/admin/orders/history` berpaginasi dengan filter `outlet_id`, `status` (default `SELESAI,DIBATALKAN`), `date_from`, `date_to` (berdasarkan `pickup_date`), dan `search` (kode pengambilan persis atau nama/nomor HP pelanggan); urutan `created_at` terbaru.
- [ ] Admin melihat semua outlet; barista otomatis hanya outlet miliknya dan `outlet_id` lain ditolak `403 OUTLET_MISMATCH`.
- [ ] `GET /api/v1/admin/orders/{id}` mengembalikan pesanan lengkap beserta `status_logs` (`changed_by`, `from_status`, `to_status`, `changed_at`); barista outlet lain mendapat `403 OUTLET_MISMATCH`.
- [ ] Route `history` didaftarkan sebelum `{orderId}`; query memakai eager loading (`outlet`, `customer`, `items`) tanpa N+1 dan p95 < 300 ms.
- [ ] Skenario `QA-21` lulus.

**20. `[API-10]` Pengaturan Akun: Profil, Foto Profil & Ganti Password**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: `API-03`

Kriteria Selesai:

- [ ] `PUT /api/v1/profile` memvalidasi `name`, `email` (unik kecuali milik sendiri), dan `phone_number` (wajib format HP Indonesia untuk `customer`, opsional untuk staf); `role` dan `outlet_id` tidak bisa diubah.
- [ ] `POST /api/v1/profile/photo` (`multipart/form-data`) memvalidasi `jpg/jpeg/png/webp`, maks 2 MB, dimensi maks 4000×4000; file disimpan di disk `public` dengan nama acak, file lama dihapus, dan `profile_photo_url` (URL absolut) muncul di `UserResource`. `DELETE /api/v1/profile/photo` mengosongkannya.
- [ ] `PUT /api/v1/profile/password` mewajibkan `current_password` benar (`422 CURRENT_PASSWORD_INVALID`), password baru min 8 dan berbeda dari yang lama, mencabut token lain selain token aktif, dan dibatasi 5 request/menit per user.
- [ ] Skenario `QA-22` dan `QA-23` lulus.

**21. `[API-11]` Reset Password via OTP Email & Rate Limiting**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: `API-03`

Kriteria Selesai:

- [ ] Dua endpoint `forgot-password` dan `reset-password` berfungsi untuk semua role; `reset-password` menerima `email`, `otp`, `password`, `password_confirmation` dalam satu request; OTP 6 digit (`random_int`) disimpan ter-hash, berlaku 10 menit, maks 5 kali salah; tanpa `reset_token` (BR-09).
- [ ] `forgot-password` selalu membalas `200` identik (email terdaftar, tidak terdaftar, atau akun nonaktif) dan mengirim email OTP lewat queue (`Mailable` berbahasa Indonesia) hanya untuk akun terdaftar dan aktif.
- [ ] Validasi format password didahulukan di `reset-password` (gagal format tidak memakan percobaan OTP); email tanpa OTP aktif → `OTP_INVALID` seragam.
- [ ] `RateLimiter::for` untuk `forgot-password` dan `reset-password` sesuai tabel 3.5; `ThrottleRequestsException` dipetakan ke `429 TOO_MANY_REQUESTS` dengan `Retry-After`.
- [ ] Reset sukses mengganti password, menghapus record OTP, mencabut seluruh token user, dan menghapus seluruh `user_device_tokens` milik user tersebut; scheduler harian membersihkan baris kedaluwarsa.
- [ ] Skenario `QA-24` s.d. `QA-27` lulus (email di-fake dengan `Mail::fake()`).

**22. `[API-12]` Push Notification Otomatis via FCM HTTP v1 API (`SIAP_DIAMBIL` & `DIBATALKAN` Staf) & Manajemen Device Token**
Label: `API` · Assignee: `@teddyirwn` · Dependensi: `API-06`

Kriteria Selesai:

- [ ] Endpoint `POST /api/v1/device-tokens` (`token` min 10 max 255, `platform: android|ios`) dan `DELETE /api/v1/device-tokens` (`token`, idempoten) khusus `role: customer` (non-customer → `403 FORBIDDEN`). Upsert berbasis `token` otomatis memindahkan `user_id` jika token berpindah akun di perangkat sama.
- [ ] Service `FcmClient` memakai FCM HTTP v1 API (`POST {FCM_BASE_URL}/v1/projects/{FCM_PROJECT_ID}/messages:send`) dengan OAuth2 Bearer token Service Account dari `FCM_CREDENTIALS_PATH` yang di-cache ±50 menit; konfigurasi di `config/services.php` dari `FCM_ENABLED`, `FCM_PROJECT_ID`, `FCM_CREDENTIALS_PATH`, `FCM_BASE_URL`.
- [ ] Job `SendOrderStatusPush` didispatch `afterCommit()` **hanya** pada transisi oleh staf `DIPROSES → SIAP_DIAMBIL` dan `MENUNGGU → DIBATALKAN` (tidak pada pembatalan mandiri pelanggan); `$tries = 3`, backoff `[30, 120, 300]` detik, timeout HTTP 15 detik, timeout job 30 detik (`retry_after` queue > timeout job).
- [ ] Idempoten tanpa tabel log: dispatch tepat satu kali per event dijamin state machine + `lockForUpdate()`; retry job hanya pada kegagalan transien.
- [ ] Payload dibangun dari snapshot (BR-05) untuk `SIAP_DIAMBIL` (`ORDER_READY`) maupun `cancel_reason` untuk `DIBATALKAN` (`ORDER_CANCELLED`), lengkap dengan `data.order_id` bertipe string dan `android.priority = HIGH` (`channel_id: kopikita_orders`).
- [ ] Token invalid/`UNREGISTERED` (HTTP 404) langsung dihapus dari `user_device_tokens` tanpa retry; pelanggan tanpa token dilewati + log info tanpa retry; kegagalan akhir masuk `failed_jobs` tanpa memengaruhi respons `PATCH .../status` (best-effort).
- [ ] Skenario `QA-28`, `QA-29`, `QA-30`, dan `QA-31` lulus dengan `Http::fake()`; `FCM_ENABLED=false` melewati pengiriman.

**23. `[FE-06]` Master Data Admin: Outlet, Pengguna & Kategori**
Label: `frontend` · Assignee: `@fella404` · Dependensi: `FE-01`

Kriteria Selesai:

- [ ] Sidebar Master Data (Outlet, Pengguna, Kategori) hanya tampil untuk `admin`; rute dijaga guard role.
- [ ] Outlet: tabel dengan pencarian dan filter status, form tambah/ubah (validasi jam tutup setelah jam buka), toggle aktif dengan catatan dampak, dan hapus dengan konfirmasi yang menampilkan `active_orders`/`active_staff` saat `OUTLET_IN_USE`.
- [ ] Pengguna: tab Barista (tambah, ubah, hapus; password opsional saat ubah; peringatan bahwa barista akan keluar dari sesi) dan tab Pelanggan tanpa tombol tambah/ubah/hapus; filter role/outlet/status dan pencarian.
- [ ] Kategori: tabel terurut `sort_order`, form `name`/`slug`/`icon`/`sort_order`, dan pesan jelas saat `CATEGORY_IN_USE`.
- [ ] Pemanggilan API lewat `services/` (`outletService`, `userService`, `categoryService`) sesuai arsitektur `FE-05`.

**24. `[FE-07]` Halaman Riwayat Pesanan**
Label: `frontend` · Assignee: `@fella404` · Dependensi: `FE-02`

Kriteria Selesai:

- [ ] Tabel berpaginasi (kode pengambilan `JetBrains Mono`, tanggal ambil, outlet, pelanggan, total `tabular-nums`, status) dengan filter rentang tanggal, status, dan pencarian (debounce 400 ms); filter tersimpan di query string URL.
- [ ] Dropdown outlet hanya untuk Admin; Barista terkunci ke outletnya dan tidak melihat pilihan outlet lain.
- [ ] Klik baris membuka panel detail berisi item dengan harga snapshot, catatan pelanggan, alasan batal, dan jejak `status_logs`; halaman read-only.

**25. `[FE-08]` Pengaturan Akun & Lupa Password Staf**
Label: `frontend` · Assignee: `@fella404` · Dependensi: `FE-01`

Kriteria Selesai:

- [ ] Halaman Pengaturan dari menu avatar: ubah nama/email/nomor HP, unggah foto dengan pratinjau dan validasi tipe/ukuran di klien, hapus foto, dan ganti password; role dan outlet tampil read-only.
- [ ] Tautan Lupa password? di halaman login membuka alur **2 langkah** (email → OTP 6 digit + password baru + konfirmasi dalam satu layar) dengan hitung mundur kirim ulang 60 detik (kirim ulang tidak mengosongkan field password) dan penanganan `OTP_*` serta `429` (hitung mundur dari `retry_after_seconds`).
- [ ] Foto profil tampil di header (fallback avatar inisial) dan tersinkron setelah unggah/hapus.

**26. `[MOB-06]` Pengaturan Akun & Lupa Password Pelanggan**
Label: `mobile` · Assignee: `@kim-sana` · Dependensi: `MOB-01`

Kriteria Selesai:

- [ ] Layar Pengaturan (dari tab Profil): ubah nama/email/nomor HP (helper text "Nomor ini dipakai barista untuk menghubungi Anda jika ada kendala pesanan"), foto profil dari kamera/galeri (`image_picker`, maks 2 MB), hapus foto, dan ganti password.
- [ ] Setelah ganti password, sesi perangkat ini tetap aktif dan sesi lain berakhir.
- [ ] Alur Lupa password **2 layar** (email → OTP 6 digit + password baru + konfirmasi) dengan hitung mundur kedaluwarsa 10 menit, tombol kirim ulang aktif setelah 60 detik tanpa mengosongkan field password, dan penanganan `OTP_*` serta `429`.
- [ ] Seluruh target sentuh minimal `44pt` / `48dp` dan memakai tema `DESIGN.md` Light & Dark.

**27. `[MOB-07]` Integrasi Push Notification FCM Mobile (Token Lifecycle, Heads-Up Foreground & Deep-Link Tiket Pesanan)**
Label: `mobile` · Assignee: `@kim-sana` · Dependensi: `MOB-05`, `API-12`

Kriteria Selesai:

- [ ] Integrasi `firebase_core`, `firebase_messaging`, dan `flutter_local_notifications` terkonfigurasi untuk Android (target MVP; channel `kopikita_orders` dengan `Importance.max`; setup APNs iOS pasca-MVP).
- [ ] Meminta izin notifikasi OS setelah login (Android 13+ `POST_NOTIFICATIONS` / iOS) tanpa toggle opt-out terpisah di Pengaturan; bila izin ditolak, polling 5–10 detik (`MOB-05`) tetap berjalan normal sebagai fallback.
- [ ] Token FCM otomatis dikirim ke `POST /api/v1/device-tokens` saat login, saat app launch dengan sesi aktif, dan pada `onTokenRefresh`; saat logout, memanggil `DELETE /api/v1/device-tokens` secara best-effort sebelum menghapus token Sanctum lokal.
- [ ] Saat aplikasi di **foreground** (`onMessage`), tampilkan heads-up local notification dan pemicu refresh status pesanan aktif di `OrderController`.
- [ ] Saat notifikasi **diketuk** (dari foreground, background, maupun terminated via `onMessageOpenedApp` & `getInitialMessage`), langsung menavigasikan pengguna ke `OrderTicketScreen` berdasarkan `data.order_id`.

### 5.4 Contoh Perintah GitHub CLI (`gh`) untuk Membuat Label & Issues

```bash
# 1. Buat label standar di repository GitHub
gh label create "API" --color "254DD1" --description "Backend Laravel API, MySQL, Mock API & Feature Tests" --force
gh label create "frontend" --color "FF7F43" --description "Web Dashboard Barista & Admin (React)" --force
gh label create "mobile" --color "115E3B" --description "Aplikasi Mobile Pelanggan (Flutter)" --force

# 2. Contoh pembuatan issue pertama (ganti assignee sesuai username GitHub tim)
gh issue create \
  --title "[API-01] Setup Laravel API, Migrasi MySQL 10 Tabel & Seeder" \
  --label "API" \
  --assignee "username-backend" \
  --body "Lihat detail kriteria selesai pada docs/ANALYSIS.md bagian 5.3 [API-01]."
```
