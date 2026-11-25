# Analisis Teknis & Perancangan Sistem — KopiKita Pre-Order

| Atribut | Detail |
| :--- | :--- |
| **Produk** | KopiKita Pre-Order System (MVP — 3 Outlet Perkantoran) |
| **Tech Stack** | Laravel API (Backend), React (Web Barista/Admin), Flutter (Mobile Pelanggan), MySQL (Database) |
| **Referensi Dokumen** | `PRD.md`, `DESIGN.md`, `design/tokens.css` |
| **Tanggal** | 23 November 2026 |
| **Zona Waktu Sistem** | `Asia/Jakarta` (WIB / UTC+7) |

---

## 1. Pertanyaan & Asumsi

> [!NOTE]
> Bagian **Pertanyaan & Asumsi** dilewati sementara sesuai arahan tim saat ini dan akan dilengkapi pada revisi berikutnya sebelum finalisasi PR. Seluruh perancangan ERD, kontrak API, aturan transisi status, dan breakdown tugas di bawah ini mengacu langsung pada kebutuhan bisnis di `PRD.md` dan sistem desain di `DESIGN.md`.

---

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
    }

    USERS {
        bigint id PK
        varchar name
        varchar email UK
        varchar phone_number
        varchar password_hash
        enum role
        bigint outlet_id FK
        boolean is_active
    }

    CATEGORIES {
        bigint id PK
        varchar name
        varchar slug UK
        varchar icon
        int sort_order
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
```

### 2.2 Ringkasan Entitas, Kolom Penting, Constraint & Relasi

| Tabel | Kolom Penting | Constraint & Index Kunci | Relasi & Penegakan Aturan Bisnis |
| :--- | :--- | :--- | :--- |
| **`outlets`** | `id`, `code`, `name`, `location_detail`, `open_time` (`07:00:00`), `close_time` (`17:00:00`), `is_active` | `PK (id)`, `UNIQUE (code)` | Menjadi acuan lokasi dan jam operasional `07.00–17.00 WIB` (**BR-07**). Terhubung `1:N` ke `users` (staf), `outlet_menus`, dan `orders`. |
| **`users`** | `id`, `name`, `email`, `phone_number` (`VARCHAR(20)`), `password_hash`, `role` (`customer`, `barista`, `admin`), `outlet_id` (`NULL` untuk customer/admin), `is_active` | `PK (id)`, `UNIQUE (email)`, `INDEX (role, outlet_id)`, `FK (outlet_id) -> outlets.id` | Memisahkan hak akses RBAC. `phone_number` wajib bagi `customer` (`NULLABLE` untuk staf) agar barista dapat menghubungi pelanggan jika pesanan harus dibatalkan saat stok habis (**BR-04**). |
| **`categories`** | `id`, `name`, `slug`, `icon` (`VARCHAR(100)`, `NULLABLE`), `sort_order` | `PK (id)`, `UNIQUE (slug)`, `INDEX (sort_order)` | Mengelompokkan 12 menu awal ke dalam 4 kategori (`Kopi Susu`, `Kopi Klasik`, `Non-Kopi`, `Roti & Camilan`), dengan `icon` menyimpan identifier ikon Lucide (`coffee`, `cup-soda`, `croissant`) atau path ikon kategori. |
| **`menus`** | `id`, `category_id`, `code`, `name`, `description`, `base_price` (`INT UNSIGNED`), `image_url` (`VARCHAR(255)`, `NULLABLE`), `is_active`, `deleted_at` | `PK (id)`, `UNIQUE (code)`, `INDEX (category_id, is_active)`, `FK (category_id) -> categories.id` | Master menu, URL/path gambar thumbnail menu (`image_url`, `NULL` fallback ke ikon placeholder `Coffee`), dan harga dasar dalam IDR penuh (tanpa desimal). Soft delete (`deleted_at`) menjaga integritas riwayat pesanan lama. |
| **`outlet_menus`** | `id`, `outlet_id`, `menu_id`, `is_available`, `updated_at` | `PK (id)`, `UNIQUE uq_outlet_menus (outlet_id, menu_id)`, `INDEX (outlet_id, is_available)` | Mengelola status **"Habis"** secara independen per outlet (**BR-04**) tanpa memengaruhi outlet lainnya. |
| **`orders`** | `id`, `outlet_id`, `customer_id`, `pickup_code` (`CHAR(6)`), `pickup_date` (`DATE`), `status`, `total_amount` (`INT UNSIGNED`), `customer_note`, `cancel_reason`, `cancelled_at`, `created_at` | `PK (id)`, `UNIQUE uq_orders_pickup_date_code (pickup_date, pickup_code)`, `INDEX idx_orders_outlet_status_created (outlet_id, status, created_at)`, `INDEX idx_orders_customer_created (customer_id, created_at)` | Menjamin kode pengambilan 6 karakter unik per hari (**BR-06**), urutan antrean FIFO barista di jam sibuk, serta status siklus pesanan (**BR-01**, **BR-02**). |
| **`order_items`** | `id`, `order_id`, `menu_id`, `menu_name_snapshot`, `unit_price_snapshot` (`INT UNSIGNED`), `quantity` (`TINYINT UNSIGNED`), `subtotal` (`INT UNSIGNED`) | `PK (id)`, `INDEX (order_id)`, `CHECK (quantity BETWEEN 1 AND 5)` | Menegakkan batas maksimal 5 porsi per menu (**BR-03**) dan membekukan harga saat checkout agar perubahan harga menu di masa depan tidak mengubah pesanan lama (**BR-05**). |
| **`order_status_logs`** | `id`, `order_id`, `from_status` (`NULLABLE`), `to_status`, `changed_by_user_id`, `changed_at` | `PK (id)`, `INDEX (order_id, changed_at)` | Audit trail setiap perpindahan status pesanan untuk pelacakan operasional dan SLA respon barista. |

---

## 3. Kontrak API (Laravel REST API & Mock API)

### 3.1 Konvensi Umum & Strategi Mock API
- **Base URL:** `/api/v1`
- **Autentikasi:** Laravel Sanctum Bearer Token pada header `Authorization: Bearer <token>` untuk seluruh endpoint selain registrasi dan login.
- **Header Standar:** `Accept: application/json` dan `Content-Type: application/json`.
- **Format Envelope Sukses:** Seluruh respons sukses mengembalikan `{ "success": true, "message": "...", "meta": { "server_time": "ISO-8601 WIB" }, "data": ... }`.
- **Format Envelope Error:** Seluruh respons error mengembalikan `{ "success": false, "error": { "code": "...", "message": "...", "details": ... } }`.
- **Simulasi Error di Mock API:** Tim mobile (`Flutter`) dan frontend (`React`) dapat mengirim header `X-Mock-Scenario: OUTLET_CLOSED | MENU_UNAVAILABLE | MAX_QUANTITY_EXCEEDED | INVALID_STATUS_TRANSITION | ORDER_CANNOT_BE_CANCELLED` ke Mock API untuk menguji tampilan error tanpa menunggu backend selesai.

### 3.2 Daftar Lengkap Endpoint (17 Endpoint MVP)

| Grup | Method | Endpoint | Peran Diizinkan | Keterangan & Aturan Bisnis |
| :--- | :--- | :--- | :--- | :--- |
| **Auth** | `POST` | `/api/v1/auth/register` | Publik | Registrasi akun `customer`; wajib menyertakan `phone_number`. |
| **Auth** | `POST` | `/api/v1/auth/login` | Publik | Login pelanggan, barista, atau admin; mengembalikan token Sanctum. |
| **Auth** | `POST` | `/api/v1/auth/logout` | Semua terautentikasi | Mencabut token sesi aktif. |
| **Auth** | `GET` | `/api/v1/auth/me` | Semua terautentikasi | Mengambil profil pengguna login beserta `meta.server_time`. |
| **Katalog** | `GET` | `/api/v1/outlets` | Semua terautentikasi | Daftar 3 outlet beserta jam buka dan flag `is_open_now` (**BR-07**). |
| **Katalog** | `GET` | `/api/v1/categories` | Semua terautentikasi | Daftar 4 kategori menu terurut berdasarkan `sort_order` beserta `icon`. |
| **Katalog** | `GET` | `/api/v1/outlets/{outletId}/menus` | Semua terautentikasi | Daftar menu per outlet lengkap dengan `image_url` dan `is_available` (**BR-04**); dukung `?category_id=` & `?search=`. |
| **Pesanan (Mobile)** | `POST` | `/api/v1/orders` | `customer` | Membuat pesanan baru; menegakkan **BR-03, BR-04, BR-05, BR-06, BR-07**. |
| **Pesanan (Mobile)** | `GET` | `/api/v1/orders` | `customer` | Daftar pesanan milik pelanggan login; filter `?scope=active` atau `?scope=history`. |
| **Pesanan (Mobile)** | `GET` | `/api/v1/orders/{orderId}` | `customer` | Detail pesanan milik sendiri (item snapshot, pickup code, log status). |
| **Pesanan (Mobile)** | `POST` | `/api/v1/orders/{orderId}/cancel` | `customer` | Membatalkan pesanan milik sendiri khusus jika status masih `MENUNGGU` (**BR-01**). |
| **Operasional (Web)** | `GET` | `/api/v1/admin/outlets/{outletId}/orders` | `barista`, `admin` | Antrean FIFO per outlet beserta `customer` (`name`, `phone_number`) untuk kontak pembatalan (**BR-04**); filter `?status=`, `?pickup_code=`, `?date=today`. Barista dibatasi ke `outlet_id` miliknya. |
| **Operasional (Web)** | `PATCH` | `/api/v1/admin/outlets/{outletId}/orders/{orderId}/status` | `barista`, `admin` | Mengubah status sesuai transisi sah (**BR-01, BR-02**) menggunakan `SELECT ... FOR UPDATE`; `DIBATALKAN` wajib menyertakan `cancel_reason` (min 5 karakter). |
| **Operasional (Web)** | `PATCH` | `/api/v1/admin/outlets/{outletId}/menus/{menuId}/availability` | `barista`, `admin` | Toggle cepat status `is_available` (`true`/`false`) per outlet (**BR-04**). |
| **Master Menu (Web)** | `POST` | `/api/v1/admin/menus` | `admin` | Menambah menu baru (termasuk detail gambar `image_url`) dan menginisialisasi `outlet_menus` di 3 outlet. |
| **Master Menu (Web)** | `PUT` | `/api/v1/admin/menus/{menuId}` | `admin` | Mengubah detail/gambar (`image_url`)/harga menu tanpa mengubah pesanan lama (**BR-05**). |
| **Master Menu (Web)** | `DELETE` | `/api/v1/admin/menus/{menuId}` | `admin` | Soft delete menu agar tidak bisa dipesan lagi tanpa merusak data historis. |

### 3.3 Contoh Request & Response Endpoint Inti

#### 1. `POST /api/v1/auth/register` (Wajib Nomor HP)
**Request:**
```json
{
  "name": "Rina Pratiwi",
  "email": "rina.pratiwi@perkantoran.id",
  "phone_number": "081234567890",
  "password": "Password123!"
}
```
**Response `201 Created`:**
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

#### 2. `GET /api/v1/outlets`
**Response `200 OK`:**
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

#### 3. `GET /api/v1/outlets/1/menus`
**Response `200 OK` (cuplikan menu tersedia & menu habis):**
```json
{
  "success": true,
  "message": "Katalog menu outlet berhasil dimuat",
  "meta": { "server_time": "2026-11-23T08:03:00+07:00" },
  "data": {
    "outlet": { "id": 1, "code": "OUT-01", "name": "KopiKita Sudirman Plaza", "is_open_now": true },
    "menus": [
      {
        "id": 1,
        "code": "MN-01",
        "name": "Es Kopi Susu Gula Aren",
        "description": "Espresso house blend, susu segar, dan gula aren organik.",
        "base_price": 22000,
        "image_url": "/storage/menus/mn-01.jpg",
        "is_available": true,
        "category": { "id": 1, "slug": "kopi-susu", "name": "Kopi Susu", "icon": "coffee" }
      },
      {
        "id": 10,
        "code": "MN-10",
        "name": "Butter Croissant",
        "description": "Pastry renyah berlapis dengan mentega Prancis panggang hangat.",
        "base_price": 22000,
        "image_url": "/storage/menus/mn-10.jpg",
        "is_available": false,
        "category": { "id": 4, "slug": "roti-camilan", "name": "Roti & Camilan", "icon": "croissant" }
      }
    ]
  }
}
```

#### 4. `POST /api/v1/orders` (Buat Pesanan Pre-Order)
**Request:**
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
**Response `201 Created`:**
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

#### 5. `POST /api/v1/orders/104/cancel` (Pembatalan oleh Pelanggan)
**Request:**
```json
{
  "cancel_reason": "Salah pilih outlet"
}
```
**Response `200 OK` (saat status masih `MENUNGGU`):**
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
**Response Error `422 Unprocessable Entity` (jika sudah `DIPROSES` atau lebih lanjut):**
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

#### 6. `GET /api/v1/admin/outlets/1/orders?status=MENUNGGU` (Layar Barista)
**Response `200 OK`:**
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
        { "menu_id": 1, "menu_name_snapshot": "Es Kopi Susu Gula Aren", "unit_price_snapshot": 22000, "quantity": 2, "subtotal": 44000 },
        { "menu_id": 12, "menu_name_snapshot": "Smoked Beef & Cheese Sandwich", "unit_price_snapshot": 28000, "quantity": 1, "subtotal": 28000 }
      ]
    }
  ]
}
```

#### 7. `PATCH /api/v1/admin/outlets/1/orders/104/status` (Ubah Status oleh Barista)
**Request:**
```json
{
  "status": "DIPROSES"
}
```
**Response `200 OK`:**
```json
{
  "success": true,
  "message": "Status pesanan berhasil diperbarui",
  "data": { "...objek OrderResource..." }
}
```
**Response Error `422 Unprocessable Entity` (contoh melompat `MENUNGGU` → `SELESAI`):**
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

#### 8. `PATCH /api/v1/admin/outlets/1/menus/10/availability` (Toggle Stok Habis)
**Request:**
```json
{
  "is_available": false
}
```
**Response `200 OK`:**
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

#### 9. `GET /api/v1/categories` (Daftar Kategori & Ikon)
**Response `200 OK`:**
```json
{
  "success": true,
  "message": "Daftar kategori berhasil dimuat",
  "meta": { "server_time": "2026-11-23T08:02:30+07:00" },
  "data": [
    { "id": 1, "slug": "kopi-susu", "name": "Kopi Susu", "icon": "coffee", "sort_order": 1 },
    { "id": 2, "slug": "kopi-klasik", "name": "Kopi Klasik", "icon": "coffee", "sort_order": 2 },
    { "id": 3, "slug": "non-kopi", "name": "Non-Kopi", "icon": "cup-soda", "sort_order": 3 },
    { "id": 4, "slug": "roti-camilan", "name": "Roti & Camilan", "icon": "croissant", "sort_order": 4 }
  ]
}
```

### 3.4 Kamus Kode HTTP & Error Code Bisnis

| HTTP Status | `error.code` | Kondisi Pemicu | Contoh Penanganan di Klien |
| :---: | :--- | :--- | :--- |
| `401` | `UNAUTHENTICATED` | Token Sanctum tidak ada, kedaluwarsa, atau dicabut. | Arahkan ulang ke layar Login. |
| `403` | `FORBIDDEN` | Peran tidak berwenang (mis. `customer` memanggil `/admin/*`). | Tampilkan pesan akses ditolak. |
| `403` | `OUTLET_MISMATCH` | Barista mencoba melihat/mengubah pesanan atau stok milik outlet lain. | Kunci UI barista pada outlet penugasan. |
| `404` | `RESOURCE_NOT_FOUND` | ID pesanan, outlet, atau menu tidak ditemukan. | Tampilkan empty state / muat ulang daftar. |
| `409` | `ORDER_STATUS_CONFLICT` | Race condition: status pesanan baru saja berubah saat aksi dikirim. | Muat ulang status pesanan terbaru dan beri tahu pengguna. |
| `422` | `VALIDATION_ERROR` | Format email/nomor HP/field wajib tidak valid. | Sorot field form yang bermasalah. |
| `422` | `OUTLET_CLOSED` | `POST /orders` dilakukan di luar `07:00:00`–`17:00:00 WIB` (**BR-07**). | Tampilkan banner jam operasional; pertahankan isi keranjang. |
| `422` | `MENU_UNAVAILABLE` | Satu/lebih menu di keranjang ditandai "Habis" (**BR-04**). | Tandai item habis pada layar keranjang agar dihapus pelanggan. |
| `422` | `MAX_QUANTITY_EXCEEDED` | Jumlah untuk salah satu `menu_id` (setelah agregasi duplikat) < 1 atau > 5 (**BR-03**). | Tampilkan peringatan batas maks 5 porsi per menu. |
| `422` | `INVALID_STATUS_TRANSITION` | Percobaan melompat status, mundur status, atau mengubah status final (**BR-02**). | Muat ulang papan antrean dan kunci aksi ke transisi sah. |
| `422` | `ORDER_CANNOT_BE_CANCELLED` | Pembatalan saat status sudah `DIPROSES`, `SIAP_DIAMBIL`, atau `SELESAI` (**BR-01**). | Sembunyikan tombol batal dan refresh status. |
| `500` | `PICKUP_CODE_GENERATION_FAILED` | Gagal membuat kode unik 6 karakter setelah batas retry (**BR-06**). | Tampilkan opsi coba lagi. |

**Contoh Payload Error Bisnis:**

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
```

```json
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
```

```json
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

---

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

Garis **solid (`-->`)** menunjukkan 4 transisi sah; garis **putus-putus (`-.->`)** menunjukkan transisi yang ditolak oleh sistem (**BR-01**, **BR-02**).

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

| Status Awal | Status Tujuan | Keputusan | Aktor Berwenang | Respons API / Kode Error |
| :--- | :--- | :---: | :--- | :--- |
| `MENUNGGU` | `MENUNGGU` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` |
| `MENUNGGU` | `DIPROSES` | **BOLEH** | `barista` (outlet terkait), `admin` | `200 OK` |
| `MENUNGGU` | `SIAP_DIAMBIL` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (lompat status) |
| `MENUNGGU` | `SELESAI` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (lompat status) |
| `MENUNGGU` | `DIBATALKAN` | **BOLEH** | `customer` (pemilik), `barista` (outlet terkait), `admin` | `200 OK` |
| `DIPROSES` | `MENUNGGU` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (mundur status) |
| `DIPROSES` | `DIPROSES` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` |
| `DIPROSES` | `SIAP_DIAMBIL` | **BOLEH** | `barista` (outlet terkait), `admin` | `200 OK` |
| `DIPROSES` | `SELESAI` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (lompat status) |
| `DIPROSES` | `DIBATALKAN` | **DITOLAK** | — | `422 ORDER_CANNOT_BE_CANCELLED` (**BR-01**) |
| `SIAP_DIAMBIL` | `MENUNGGU` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (mundur status) |
| `SIAP_DIAMBIL` | `DIPROSES` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (mundur status) |
| `SIAP_DIAMBIL` | `SIAP_DIAMBIL` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` |
| `SIAP_DIAMBIL` | `SELESAI` | **BOLEH** | `barista` (outlet terkait), `admin` | `200 OK` |
| `SIAP_DIAMBIL` | `DIBATALKAN` | **DITOLAK** | — | `422 ORDER_CANNOT_BE_CANCELLED` (**BR-01**) |
| `SELESAI` | `MENUNGGU` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (status final) |
| `SELESAI` | `DIPROSES` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (status final) |
| `SELESAI` | `SIAP_DIAMBIL` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (status final) |
| `SELESAI` | `SELESAI` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (status final) |
| `SELESAI` | `DIBATALKAN` | **DITOLAK** | — | `422 ORDER_CANNOT_BE_CANCELLED` (status final) |
| `DIBATALKAN` | `MENUNGGU` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (status final) |
| `DIBATALKAN` | `DIPROSES` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (status final) |
| `DIBATALKAN` | `SIAP_DIAMBIL` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (status final) |
| `DIBATALKAN` | `SELESAI` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (status final) |
| `DIBATALKAN` | `DIBATALKAN` | **DITOLAK** | — | `422 INVALID_STATUS_TRANSITION` (status final) |

### 4.4 Penanganan Konkurensi (*Race Condition*)
Untuk mencegah konflik ketika pelanggan membatalkan pesanan pada milidetik yang sama dengan barista memproses pesanan (`MENUNGGU` → `DIBATALKAN` vs `MENUNGGU` → `DIPROSES`):
1. Seluruh aksi ubah status dan pembatalan dijalankan di dalam `DB::transaction()`.
2. Baris pesanan dikunci dengan *pessimistic lock*: `Order::whereKey($id)->lockForUpdate()->firstOrFail()` (`SELECT ... FOR UPDATE`).
3. Transaksi yang lebih dulu mendapatkan kunci memeriksa status terkini (`MENUNGGU`), memperbarui status, dan mencatat `order_status_logs`.
4. Transaksi kedua otomatis membaca status terbaru setelah kunci dilepas, lalu gagal validasi transisi dengan HTTP `409 ORDER_STATUS_CONFLICT` atau `422 ORDER_CANNOT_BE_CANCELLED`.

---

## 5. Breakdown Task (GitHub Issues)

### 5.1 Konvensi Label & Assignee Tim

| Label GitHub | Warna Rekomendasi | Cakupan Pekerjaan | Placeholder Assignee |
| :--- | :--- | :--- | :--- |
| **`API`** | `#254DD1` | Laravel API, migrasi & seeder MySQL, OpenAPI & Mock API, Feature Tests | `@backend-dev` |
| **`frontend`** | `#FF7F43` | Dashboard Web Barista & Admin (React + `design/tokens.css`) | `@frontend-dev` |
| **`mobile`** | `#115E3B` | Aplikasi Mobile Pelanggan (Flutter + Tema Light/Dark `DESIGN.md`) | `@mobile-dev` |

> [!TIP]
> Ganti placeholder assignee (`@backend-dev`, `@frontend-dev`, `@mobile-dev`) dengan username GitHub anggota tim sebenarnya saat memindahkan daftar issue di bawah ke tab **GitHub Issues**.

### 5.2 Ringkasan 16 GitHub Issues

| Kode | Judul Issue | Label | Assignee | Dependensi |
| :--- | :--- | :--- | :--- | :--- |
| `API-01` | Setup Laravel API, Migrasi MySQL 8 Tabel & Seeder (3 Outlet, 4 Kategori, 12 Menu) | `API` | `@backend-dev` | — |
| `API-02` | Spesifikasi OpenAPI 3.0 & Mock API dengan Seed Fixture & Simulasi Error | `API` | `@backend-dev` | — |
| `API-03` | Autentikasi Laravel Sanctum (`phone_number` Wajib Pelanggan) & Middleware RBAC | `API` | `@backend-dev` | `API-01` |
| `API-04` | Endpoint Katalog Outlet/Menu, Toggle Stok per Outlet (`BR-04`) & CRUD Menu Admin (`BR-05`) | `API` | `@backend-dev` | `API-03` |
| `API-05` | Endpoint Buat Pesanan & Pembatalan Pelanggan (`BR-01`, `BR-03`–`BR-07`) | `API` | `@backend-dev` | `API-04` |
| `API-06` | Endpoint Antrean Barista FIFO (+ Kontak HP), State Machine (`PATCH`) & Feature Tests 7 Aturan | `API` | `@backend-dev` | `API-05` |
| `FE-01` | Setup Proyek React, Integrasi `design/tokens.css`, Lucide Icons & Login Staf | `frontend` | `@frontend-dev` | `API-02` |
| `FE-02` | Layar Antrean Pesanan Masuk per Outlet (FIFO 3 Kolom, Auto-Refresh 5s, Cari Kode, Kontak HP) | `frontend` | `@frontend-dev` | `FE-01` |
| `FE-03` | Aksi Ubah Status Terkunci (`BR-02`), Pembatalan di `MENUNGGU` & Penanganan Konflik | `frontend` | `@frontend-dev` | `FE-02` |
| `FE-04` | Halaman Toggle Stok Menu 1-Klik (`BR-04`) & Manajemen CRUD Menu/Kategori Admin | `frontend` | `@frontend-dev` | `FE-01` |
| `FE-05` | Refactor Arsitektur Berlapis Web (`services` / `store` / `components`) | `frontend` | `@frontend-dev` | `FE-01` |
| `MOB-01` | Setup Proyek Flutter, Implementasi Tema Light/Dark, Env Mock API & Auth (Register `phone_number`) | `mobile` | `@mobile-dev` | `API-02` |
| `MOB-02` | Layar Pilih 3 Outlet (Status Buka/Tutup `BR-07`) & Katalog 12 Menu / 4 Kategori (`BR-04`) | `mobile` | `@mobile-dev` | `MOB-01` |
| `MOB-03` | Manajemen Keranjang (Single-Outlet, Stepper Maks 5 Porsi `BR-03`, Banner Tutup `BR-07`) | `mobile` | `@mobile-dev` | `MOB-02` |
| `MOB-04` | Alur Checkout Pre-Order, Penanganan Error Bisnis & Tiket Kode Pengambilan 6 Karakter (`BR-06`) | `mobile` | `@mobile-dev` | `MOB-03` |
| `MOB-05` | Layar Pantau Status (Polling 5–10s), Riwayat Harga Snapshot (`BR-05`) & Pembatalan `MENUNGGU` | `mobile` | `@mobile-dev` | `MOB-04` |

### 5.3 Detail Issue & Kriteria Selesai (*Acceptance Criteria*)

#### 1. `[API-01]` Setup Laravel API, Migrasi MySQL 8 Tabel & Seeder
- **Label:** `API` · **Assignee:** `@teddyirwn` · **Dependensi:** Tidak ada
- **Kriteria Selesai:**
  - [ ] Proyek Laravel API dikonfigurasi pada zona waktu `Asia/Jakarta` dan seluruh 8 tabel (`outlets`, `users`, `categories`, `menus`, `outlet_menus`, `orders`, `order_items`, `order_status_logs`) termigrasi sukses di MySQL InnoDB.
  - [ ] Kolom `users.phone_number` (`VARCHAR(20)`), `categories.icon` (`VARCHAR(100)`, `NULLABLE`), `menus.image_url` (`VARCHAR(255)`, `NULLABLE`), `UNIQUE (pickup_date, pickup_code)` pada `orders`, `UNIQUE (outlet_id, menu_id)` pada `outlet_menus`, serta `CHECK (quantity BETWEEN 1 AND 5)` pada `order_items` aktif di skema DB.
  - [ ] `php artisan migrate:fresh --seed` mengisi tepat **3 outlet**, **4 kategori** (beserta `icon`), **12 menu** (beserta `image_url`), **36 kombinasi `outlet_menus`** (termasuk `MN-10` habis di `OUT-01` dan `MN-07` habis di `OUT-02`), serta 4 akun uji (`customer1` dengan nomor HP, 2 `barista`, 1 `admin`).

#### 2. `[API-02]` Spesifikasi OpenAPI 3.0 & Mock API Paralel (P0)
- **Label:** `API` · **Assignee:** `@teddyirwn` · **Dependensi:** Tidak ada
- **Kriteria Selesai:**
  - [ ] File `openapi.yaml` mencakup seluruh 17 endpoint v1 lengkap dengan skema envelope sukses/error sesuai Bagian 3.
  - [ ] Mock API berjalan lokal (mis. Prism / Mockoon / JSON Server) memuat fixture identik 3 outlet, 4 kategori, dan 12 menu.
  - [ ] Mendukung header `X-Mock-Scenario` untuk menyimulasikan error `OUTLET_CLOSED`, `MENU_UNAVAILABLE`, `MAX_QUANTITY_EXCEEDED`, `INVALID_STATUS_TRANSITION`, dan `ORDER_CANNOT_BE_CANCELLED`.

#### 3. `[API-03]` Autentikasi Laravel Sanctum & Kontrol Akses RBAC
- **Label:** `API` · **Assignee:** `@teddyirwn` · **Dependensi:** `API-01`
- **Kriteria Selesai:**
  - [ ] Endpoint `POST /api/v1/auth/register` memvalidasi dan menyimpan `phone_number` (wajib format nomor HP Indonesia) untuk akun `customer` baru.
  - [ ] Endpoint `login`, `logout`, dan `me` berfungsi dengan Bearer Token Sanctum dan menyertakan `meta.server_time`.
  - [ ] Middleware/Policy menolak `customer` mengakses `/api/v1/admin/*` (`403 FORBIDDEN`) dan menolak `barista` mengakses data outlet selain `outlet_id` miliknya (`403 OUTLET_MISMATCH`).

#### 4. `[API-04]` Endpoint Katalog, Toggle Stok per Outlet & CRUD Menu Admin
- **Label:** `API` · **Assignee:** `@teddyirwn` · **Dependensi:** `API-03`
- **Kriteria Selesai:**
  - [ ] `GET /api/v1/outlets` menghitung `is_open_now` berdasarkan waktu server `07:00:00–17:00:00 WIB` (**BR-07**).
  - [ ] `GET /api/v1/categories` mengembalikan daftar kategori beserta `icon`, dan `GET /api/v1/outlets/{outletId}/menus` mendukung filter `category_id` dan `search`, serta mengembalikan `image_url` dan `is_available` per outlet (**BR-04**).
  - [ ] `PATCH /api/v1/admin/outlets/{outletId}/menus/{menuId}/availability` mengubah stok 1 outlet tanpa mengubah outlet lain.
  - [ ] `POST`, `PUT`, dan `DELETE` (soft delete) pada `/api/v1/admin/menus` (termasuk field gambar `image_url`) hanya dapat diakses `admin`; menambah menu baru otomatis menginisialisasi `outlet_menus` di seluruh 3 outlet, dan mengubah harga menu tidak menyentuh `order_items` lama (**BR-05**).

#### 5. `[API-05]` Endpoint Buat Pesanan (`POST /orders`) & Pembatalan Pelanggan
- **Label:** `API` · **Assignee:** `@teddyirwn` · **Dependensi:** `API-04`
- **Kriteria Selesai:**
  - [ ] `POST /api/v1/orders` menolak pesanan di luar `07:00:00–17:00:00 WIB` (`422 OUTLET_CLOSED`, **BR-07**).
  - [ ] Payload item digabungkan berdasarkan `menu_id` sebelum validasi sehingga duplikasi item > 5 tetap ditolak (`422 MAX_QUANTITY_EXCEEDED`, **BR-03**).
  - [ ] Di dalam `DB::transaction()`, sistem menolak item habis (`422 MENU_UNAVAILABLE`, **BR-04**), menyalin `menu_name_snapshot` & `unit_price_snapshot` dari DB (**BR-05**), dan menghasilkan `pickup_code` 6 karakter alfabet bebas-ambigu unik per `pickup_date` dengan mekanisme retry (**BR-06**).
  - [ ] `GET /api/v1/orders`, `GET /api/v1/orders/{id}`, dan `POST /api/v1/orders/{id}/cancel` hanya berlaku untuk pemilik pesanan; pembatalan memakai `lockForUpdate()` dan hanya sukses jika status masih `MENUNGGU` (**BR-01**).

#### 6. `[API-06]` Endpoint Antrean Barista, State Machine & Feature Tests 7 Aturan
- **Label:** `API` · **Assignee:** `@teddyirwn` · **Dependensi:** `API-05`
- **Kriteria Selesai:**
  - [ ] `GET /api/v1/admin/outlets/{outletId}/orders` mengembalikan daftar terurut FIFO (`created_at ASC` untuk `MENUNGGU`), mendukung filter `status`, `pickup_code`, dan `date=today`, serta menyertakan `customer.name` dan `customer.phone_number`.
  - [ ] `PATCH /api/v1/admin/outlets/{outletId}/orders/{id}/status` memakai `lockForUpdate()`, hanya mengizinkan transisi sah sesuai matriks 5×5 (**BR-01, BR-02**), wajib `cancel_reason` (min 5 karakter) saat `DIBATALKAN`, dan mencatat setiap transisi ke `order_status_logs`.
  - [ ] Seluruh 14 skenario uji QA pada `PRD.md` Bagian 10 (`QA-01` s.d. `QA-14`, termasuk batas jam `06:59:59`/`07:00:00`/`17:00:00`/`17:00:01` dan race condition) lulus 100% di PHPUnit/Pest.

#### 7. `[FE-01]` Setup Proyek React, Token CSS & Autentikasi Staf
- **Label:** `frontend` · **Assignee:** `@fella404` · **Dependensi:** `API-02`
- **Kriteria Selesai:**
  - [ ] Proyek React terhubung ke `VITE_API_BASE_URL` (Mock API saat dev) dan mengimpor `design/tokens.css`, Google Fonts (`Outfit`, `Work Sans`, `JetBrains Mono`), serta `lucide-react`.
  - [ ] Halaman login memvalidasi kredensial staf (`barista` / `admin`), menyimpan sesi aman, dan menolak akun `customer`.
  - [ ] Barista otomatis terkunci ke outlet penugasannya, sedangkan Admin memiliki *outlet switcher* untuk berpindah antara `OUT-01`, `OUT-02`, dan `OUT-03`.

#### 8. `[FE-02]` Layar Antrean Pesanan Masuk per Outlet (Order Queue Board)
- **Label:** `frontend` · **Assignee:** `@fella404` · **Dependensi:** `FE-01`
- **Kriteria Selesai:**
  - [ ] Papan antrean menampilkan 3 kolom aktif (`MENUNGGU` berurutan FIFO, `DIPROSES`, `SIAP_DIAMBIL`) plus tab `Riwayat Hari Ini` (`SELESAI`, `DIBATALKAN`).
  - [ ] Setiap kartu menampilkan kode pengambilan 6 karakter ukuran ≥ `28px` `JetBrains Mono`, item + kuantitas, catatan pelanggan, total `tabular-nums`, dan **nama + nomor HP pelanggan** (dengan tautan `tel:` / tombol salin 1-klik untuk kontak pembatalan **BR-04**).
  - [ ] Mendukung live search berdasarkan kode pengambilan 6 karakter dan auto-refresh polling setiap 5 detik tanpa memicu layout shift.

#### 9. `[FE-03]` Aksi Ubah Status Terkunci (State-Locked) & Penanganan Konflik
- **Label:** `frontend` · **Assignee:** `@fella404` · **Dependensi:** `FE-02`
- **Kriteria Selesai:**
  - [ ] Kartu `MENUNGGU` hanya menampilkan tombol **Mulai Proses** (`→ DIPROSES`) dan **Batalkan** (`→ DIBATALKAN` dengan dialog konfirmasi); kartu `DIPROSES` hanya menampilkan **Tandai Siap Diambil**; kartu `SIAP_DIAMBIL` hanya menampilkan **Serahkan & Selesai** (**BR-02**).
  - [ ] Jika backend mengembalikan `409 ORDER_STATUS_CONFLICT` atau `422 ORDER_CANNOT_BE_CANCELLED` (mis. pelanggan terlanjur membatalkan), UI menampilkan notifikasi jelas dan langsung menyegarkan daftar antrean.
  - [ ] Seluruh kontrol aksi lulus kontras WCAG AA (`#171412` di atas `#FF7F43`, `#FFFFFF` di atas `#254DD1`) di Light Mode maupun Dark Mode.

#### 10. `[FE-04]` Toggle Stok Menu 1-Klik & Manajemen CRUD Menu Admin
- **Label:** `frontend` · **Assignee:** `@fella404` · **Dependensi:** `FE-01`
- **Kriteria Selesai:**
  - [ ] Tab **"Stok Menu Outlet"** tersedia untuk `barista` dan `admin` untuk mengganti status `Tersedia` / `Habis` per outlet dalam 1 klik (**BR-04**).
  - [ ] Halaman **"Master Menu & Kategori"** hanya tampil untuk `admin` dengan fitur tambah, edit harga/deskripsi/gambar (`image_url` beserta pratinjau gambar), pengelolaan `icon` kategori, dan hapus menu.
  - [ ] Modal edit harga menu menampilkan teks pengingat bahwa perubahan harga tidak mengubah pesanan yang sudah dibuat (**BR-05**).

#### 11. `[FE-05]` Refactor Arsitektur Berlapis Web (`services` / `store` / `components`)
- **Label:** `frontend` · **Assignee:** `@fella404` · **Dependensi:** `FE-01`
- **Latar Belakang:** Kode web saat ini mencampur tanggung jawab: pemanggilan API ada di dalam komponen/halaman (mis. `pages/LoginPage.jsx`, `components/AppSidebar.jsx`), di dalam store (`store/orderStore.js`), sementara `store/orderSelectors.js` mencampur logika antrean, aturan transisi status, dan formatter tampilan. Belum ada lapisan khusus untuk API calls.
- **Kriteria Selesai:**
  - [ ] Terbentuk 3 lapisan yang jelas: **`services/`** (seluruh pemanggilan HTTP: `apiClient.js`, `authService.js`, `orderService.js`), **`store/`** (state UI & logika: `authStore.js`, `orderStore.js`, `orderSelectors.js`), dan **`components/` + `pages/`** (tampilan yang mengonsumsi store/service).
  - [ ] Tidak ada lagi pemanggilan `api.*` (axios) langsung di `components/` maupun `pages/`; seluruh request melewati `services/`.
  - [ ] Formatter tampilan (`formatRupiah`, `formatClock`) dipindah keluar dari `store/orderSelectors.js` ke lapisan util, sehingga `orderSelectors.js` hanya menyimpan logika antrean (`groupOrders`, `filterOrders`) dan aturan bisnis (`NEXT_ACTION`, `canCancel`).
  - [ ] Folder `lib/` yang lama (bucket ambigu `api.js`, `session.js`, `validateLogin.js`) dibubarkan; helper murni dipindah ke util.
  - [ ] Kode mati (mis. `components/queue/OutletSwitcher.jsx` yang tidak diimpor) dihapus.
  - [ ] `npm run lint`, `npm test` (`node --test src/store`), dan `npm run build` tetap hijau; perilaku fungsional (login, antrean, aksi status, logout) tidak berubah.

#### 12. `[MOB-01]` Setup Flutter, Tema `DESIGN.md`, Env Mock API & Auth Pelanggan
- **Label:** `mobile` · **Assignee:** `@kim-sana` · **Dependensi:** `API-02`
- **Kriteria Selesai:**
  - [ ] Base URL API dikonfigurasi lewat `--dart-define=API_BASE_URL` agar dapat berpindah mulus dari Mock API ke Laravel API.
  - [ ] `ThemeData` Light & Dark Mode + `KopiKitaStatusColors` diimplementasikan persis sesuai nilai hex pada `DESIGN.md` (termasuk `onPrimary: #171412` pada `#FF7F43`) dengan `Outfit`, `Work Sans`, `JetBrains Mono`, dan `phosphor_flutter`.
  - [ ] Layar Register mewajibkan input `name`, `email`, `phone_number` (validasi format HP Indonesia), dan `password`; token disimpan di `flutter_secure_storage`.

#### 13. `[MOB-02]` Layar Pilih 3 Outlet & Katalog Menu per Outlet
- **Label:** `mobile` · **Assignee:** `@kim-sana` · **Dependensi:** `MOB-01`
- **Kriteria Selesai:**
  - [ ] Layar pilih outlet menampilkan ke-3 outlet dengan indikator status `BUKA` / `TUTUP` berdasar `is_open_now` dari server (**BR-07**).
  - [ ] Layar katalog menampilkan filter tab **4 kategori** beserta `icon` masing-masing kategori, kolom pencarian menu, serta daftar menu outlet aktif dengan thumbnail gambar dari `image_url` (fallback ke ikon placeholder `Coffee` bila `null`).
  - [ ] Menu berstatus `is_available = false` tampil redup (`opacity: 0.58`) dengan badge **"Habis"** dan tombol tambah dinonaktifkan (**BR-04**); seluruh target sentuh minimal `44pt` / `48dp`.

#### 14. `[MOB-03]` Manajemen Keranjang Belanja & Validasi Batas Porsi
- **Label:** `mobile` · **Assignee:** `@kim-sana` · **Dependensi:** `MOB-02`
- **Kriteria Selesai:**
  - [ ] Keranjang menegakkan aturan 1 keranjang = 1 outlet (muncul dialog konfirmasi kosongkan keranjang jika user menambah menu dari outlet berbeda).
  - [ ] Stepper kuantitas per menu berhenti di angka `5` dengan umpan balik *"Maksimal 5 porsi per menu"* (**BR-03**), serta menyediakan field opsional `customer_note`.
  - [ ] Jika outlet tutup (`is_open_now = false`), tampil banner informatif jam buka `07.00–17.00 WIB` dan tombol checkout dinonaktifkan jelas (**BR-07**).

#### 15. `[MOB-04]` Checkout Pre-Order & Tiket Kode Pengambilan 6 Karakter
- **Label:** `mobile` · **Assignee:** `@kim-sana` · **Dependensi:** `MOB-03`
- **Kriteria Selesai:**
  - [ ] Menekan "Buat Pesanan" memanggil `POST /api/v1/orders`, mengosongkan keranjang saat sukses (`201`), dan membuka layar Tiket Pesanan Aktif.
  - [ ] Tiket menampilkan **Kode Pengambilan 6 Karakter** berukuran `32px` `JetBrains Mono` di atas kartu gelap `#171412` (`DESIGN.md` §6.2) serta rincian item & total `tabular-nums`.
  - [ ] Penolakan `OUTLET_CLOSED`, `MENU_UNAVAILABLE`, dan `MAX_QUANTITY_EXCEEDED` ditangani ramah tanpa menghapus item keranjang yang masih valid.

#### 16. `[MOB-05]` Pantau Status Pesanan, Riwayat Snapshot & Pembatalan
- **Label:** `mobile` · **Assignee:** `@kim-sana` · **Dependensi:** `MOB-04`
- **Kriteria Selesai:**
  - [ ] Layar detail pesanan aktif menampilkan stepper visual 4 tahap (`MENUNGGU` → `DIPROSES` → `SIAP_DIAMBIL` → `SELESAI`) dengan polling otomatis tiap 5–10 detik dan pull-to-refresh (berhenti polling saat mencapai status final).
  - [ ] Tombol **"Batalkan Pesanan"** hanya muncul ketika status `MENUNGGU`, menampilkan dialog konfirmasi, dan menangani konflik jika barista baru saja mengubah status menjadi `DIPROSES` (**BR-01**).
  - [ ] Halaman Riwayat Pesanan menampilkan daftar item dan total berdasarkan field `*_snapshot` dan `total_amount` dari API (**BR-05**).

### 5.4 Contoh Perintah GitHub CLI (`gh`) untuk Membuat Label & Issues

```bash
# 1. Buat label standar di repository GitHub
gh label create "API" --color "254DD1" --description "Backend Laravel API, MySQL, Mock API & Feature Tests" --force
gh label create "frontend" --color "FF7F43" --description "Web Dashboard Barista & Admin (React)" --force
gh label create "mobile" --color "115E3B" --description "Aplikasi Mobile Pelanggan (Flutter)" --force

# 2. Contoh pembuatan issue pertama (ganti assignee sesuai username GitHub tim)
gh issue create \
  --title "[API-01] Setup Laravel API, Migrasi MySQL 8 Tabel & Seeder" \
  --label "API" \
  --assignee "username-backend" \
  --body "Lihat detail kriteria selesai pada docs/ANALYSIS.md bagian 5.3 [API-01]."
```
