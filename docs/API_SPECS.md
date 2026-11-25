# API Spesifikasi — KopiKita Backend

Spesifikasi endpoint API v1 (Laravel + Sanctum). Semua path di bawah relatif terhadap base URL `/api/v1`.

- **Base URL**: `/api/v1`
- **Format**: JSON (`Content-Type: application/json`)
- **Autentikasi**: Bearer token Sanctum (`Authorization: Bearer <token>`), diperoleh dari register/login.
- **Rate limit**: `POST /auth/login` dibatasi 10 request per menit per IP (`throttle:10,1`).

## Daftar Isi

1. [Kontrak Respons](#kontrak-respons)
2. [Roles & Middleware](#roles--middleware)
3. [Katalog Error Code](#katalog-error-code)
4. [Autentikasi](#autentikasi)
5. [Katalog Publik](#katalog-publik)
6. [Pesanan — Pelanggan](#pesanan--pelanggan)
7. [Operasional — Barista & Admin](#operasional--barista--admin)
8. [Master Menu — Admin](#master-menu--admin)
9. [Referensi](#referensi)

---

## Kontrak Respons

Semua endpoint mengembalikan satu dari dua bentuk envelope berikut.

### Sukses

```json
{
  "success": true,
  "message": "string",
  "meta": {
    "server_time": "2026-01-01T10:00:00+07:00"
  },
  "data": { ... }
}
```

- `meta.server_time`: waktu server zona `Asia/Jakarta`, format ISO-8601.
- `data` dapat berupa `null` (mis. logout, delete menu).

### Error

```json
{
  "success": false,
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "string",
    "details": { ... }
  }
}
```

- `details` hanya muncul jika ada (opsional).

## Roles & Middleware

| Role | Keterangan | Pembatasan tambahan |
|------|-----------|---------------------|
| `customer` | Pelanggan aplikasi mobile | — |
| `barista` | Staf operasional outlet | Wajib `outlet_id` sesuai `{outletId}` di URL, selain itu `403 OUTLET_MISMATCH` |
| `admin` | Admin pusat | Akses semua outlet |

Registrasi publik selalu menghasilkan `role: customer`. Role barista/admin dibuat melalui seeder/admin, bukan endpoint publik.

## Katalog Error Code

| Code | HTTP | Sumber |
|------|------|--------|
| `UNAUTHENTICATED` | 401 | Token tidak ada / tidak valid |
| `INVALID_CREDENTIALS` | 401 | Email atau password salah |
| `ACCOUNT_INACTIVE` | 403 | Akun dinonaktifkan |
| `FORBIDDEN` | 403 | Role tidak berhak atas endpoint |
| `OUTLET_MISMATCH` | 403 | Barista mengakses outlet lain |
| `VALIDATION_ERROR` | 422 | Payload gagal validasi (`details` berisi per-field) |
| `RESOURCE_NOT_FOUND` | 404 | Outlet / menu / order tidak ditemukan |
| `PHONE_NUMBER_REQUIRED` | 422 | Pelanggan belum punya nomor HP saat memesan |
| `OUTLET_CLOSED` | 422 | Di luar jam operasional outlet |
| `PICKUP_DATE_INVALID` | 422 | Tanggal pickup bukan hari ini |
| `ACTIVE_ORDER_LIMIT_REACHED` | 422 | Sudah ada 3 pesanan aktif |
| `MAX_QUANTITY_EXCEEDED` | 422 | Lebih dari 5 porsi per menu |
| `MENU_UNAVAILABLE` | 422 | Menu tidak aktif / habis di outlet |
| `ORDER_CANNOT_BE_CANCELLED` | 422 | Membatalkan order yang tidak lagi MENUNGGU |
| `INVALID_STATUS_TRANSITION` | 422 | Transisi status tidak sesuai state machine |
| `PICKUP_CODE_EXHAUSTED` | 500 | Gagal membuat kode pickup unik |

---

## Autentikasi

### `POST /auth/register`

Registrasi akun pelanggan. Otomatis `role: customer`, langsung mendapat token.

**Body**

| Field | Tipe | Aturan |
|-------|------|--------|
| `name` | string | required, max 100 |
| `email` | string | required, email, max 150, unik |
| `phone_number` | string | required, format Indonesia: `08…`/`62…`/`+62…` (regex `^(\+62\|62\|0)8[1-9][0-9]{6,11}$`) |
| `password` | string | required, min 8 |

**Response 201** — `data`:

```json
{
  "token": "1|xxxxxxxx...",
  "user": { "id": 1, "name": "Budi", "email": "budi@mail.com", "phone_number": "081234567890", "role": "customer", "outlet_id": null }
}
```

**Error**: `VALIDATION_ERROR` (422), termasuk email sudah terdaftar.

### `POST /auth/login`

Login untuk semua role. Token diberi nama `kopikita-{role}`.

**Body**: `email` (required, email), `password` (required).

**Response 200** — `data`: sama seperti register.

**Error**:
- 401 `INVALID_CREDENTIALS` — kredensial salah.
- 403 `ACCOUNT_INACTIVE` — akun dinonaktifkan.
- 422 `VALIDATION_ERROR`.
- 429 — melebihi 10 percobaan/menit.

### `POST /auth/logout` 🔒

Menghapus token yang dipakai pada request ini. **Response 200** dengan `data: null`.

### `GET /auth/me` 🔒

Profil pengguna saat ini. **Response 200** — `data`: objek `user` (lihat [UserResource](#userresource)).

---

## Katalog Publik

Endpoint di bawah ini **tanpa autentikasi**.

### `GET /outlets`

Daftar outlet aktif, urut `id`.

**Response 200** — `data`: array [OutletResource](#outletresource).

```json
{
  "success": true,
  "message": "Daftar outlet berhasil dimuat",
  "meta": { "server_time": "..." },
  "data": [
    { "id": 1, "code": "KKT-01", "name": "KopiKita Gubeng", "location_detail": "Jl. ...", "open_time": "07:00:00", "close_time": "21:00:00", "is_active": true }
  ]
}
```

> Catatan: field `is_active` pada resource dihitung **dinamis** via `isOpenAt(now)` — `true` hanya jika outlet aktif **dan** waktu sekarang berada dalam rentang `open_time`–`close_time`. Bukan nilai kolom database.

### `GET /categories`

Daftar semua kategori, urut `sort_order` lalu `id`.

**Response 200** — `data`: array [CategoryResource](#categoryresource).

```json
{ "id": 1, "slug": "kopi-susu", "name": "Kopi Susu", "icon": "coffee", "sort_order": 1 }
```

### `GET /outlets/{outletId}/menus`

Katalog menu aktif milik satu outlet.

**Query params** (opsional):

| Param | Tipe | Efek |
|-------|------|------|
| `category_id` | integer | Filter per kategori |
| `search` | string | Filter `name` mengandung teks (LIKE `%teks%`) |

**Response 200** — `data`:

```json
{
  "outlet": { ...OutletResource },
  "menus": [ { "id": 5, "code": "KS-GULA", "name": "Kopi Susu Gula Aren", "description": "...", "image_url": "https://...", "base_price": 18000, "is_available": true, "category": { ...CategoryResource } } ]
}
```

- `base_price` dalam **rupiah penuh** (integer, bukan satuan sen).
- `is_available` diambil dari pivot `outlet_menus` outlet tersebut.

**Error**: 404 `RESOURCE_NOT_FOUND` jika outlet tidak ada atau tidak aktif.

---

## Pesanan — Pelanggan

Semua endpoint wajib Bearer token + role `customer`.

### `GET /orders`

Daftar pesanan milik pelanggan, urut terbaru.

**Query params** (opsional):

| Param | Nilai | Efek |
|-------|-------|------|
| `group` | `active` | Hanya status `MENUNGGU`, `DIPROSES`, `SIAP_DIAMBIL` |
| `group` | `history` | Hanya status `SELESAI`, `DIBATALKAN` |
| (tanpa) | — | Semua status |

**Response 200** — `data`: array [OrderResource](#orderresource).

### `POST /orders`

Buat pesanan. Aturan bisnis yang ditegakkan server:

- **BR-01**: akun wajib punya `phone_number`.
- **BR-03**: maksimal **5 porsi per menu**; item duplikat (`menu_id` sama) dijumlahkan sebelum validasi.
- **BR-06**: pickup **harus hari ini**; `pickup_code` 6 karakter acak bebas karakter ambigu, unik per `(pickup_date, pickup_code)`.
- Maksimal **3 pesanan aktif** per pelanggan.
- Outlet harus aktif dan sedang buka.

**Body**

| Field | Tipe | Aturan |
|-------|------|--------|
| `outlet_id` | integer | required, harus outlet aktif |
| `pickup_date` | date | opsional; jika kosong = sekarang; **harus hari ini** (`YYYY-MM-DD`) |
| `customer_note` | string | opsional, max 500 |
| `items` | array | required, min 1 item |
| `items[].menu_id` | integer | required |
| `items[].quantity` | integer | required, min 1 |

**Request contoh**

```json
{
  "outlet_id": 1,
  "pickup_date": "2026-01-01",
  "customer_note": "Less sugar",
  "items": [
    { "menu_id": 5, "quantity": 2 },
    { "menu_id": 7, "quantity": 1 }
  ]
}
```

**Response 201** — `data`: [OrderResource](#orderresource) lengkap dengan `outlet`, `items`, status awal `MENUNGGU`, dan `pickup_code`.

**Error**: `PHONE_NUMBER_REQUIRED`, `RESOURCE_NOT_FOUND`, `OUTLET_CLOSED`, `PICKUP_DATE_INVALID`, `ACTIVE_ORDER_LIMIT_REACHED`, `MAX_QUANTITY_EXCEEDED`, `MENU_UNAVAILABLE` (semua 422), `VALIDATION_ERROR`, `UNAUTHENTICATED`.

Contoh error `MAX_QUANTITY_EXCEEDED`:

```json
{
  "success": false,
  "error": {
    "code": "MAX_QUANTITY_EXCEEDED",
    "message": "Maksimal 5 porsi per menu dalam satu pesanan.",
    "details": {
      "violations": [ { "menu_id": 5, "requested_quantity": 6, "max_allowed": 5 } ]
    }
  }
}
```

### `GET /orders/{orderId}`

Detail pesanan milik pelanggan (order milik pelanggan lain → 404).

**Response 200** — `data`: [OrderResource](#orderresource). **Error**: 404 `RESOURCE_NOT_FOUND`.

### `POST /orders/{orderId}/cancel`

Batalkan pesanan. Hanya boleh saat status masih `MENUNGGU`.

**Body**: `cancel_reason` — required, string, min 5, max 255.

**Response 200** — `data`: [OrderResource] dengan `status: DIBATALKAN`, `cancel_reason`, `cancelled_at` terisi.

**Error**: 404 `RESOURCE_NOT_FOUND`, 422 `ORDER_CANNOT_BE_CANCELLED` (dengan `details.current_status` dan `details.allowed_status_for_cancel`), 422 `VALIDATION_ERROR`.

---

## Operasional — Barista & Admin

Wajib Bearer token + role `barista` atau `admin`, plus middleware `outlet.access` (barista hanya boleh `{outletId}` miliknya).

### `GET /admin/outlets/{outletId}/orders`

Antrean pesanan outlet, urut `created_at` terlama dulu.

**Query params** (opsional):

| Param | Nilai | Efek |
|-------|-------|------|
| `status` | CSV, mis. `MENUNGGU,DIPROSES` | Filter status; default `MENUNGGU,SIAP_DIAMBIL,DIPROSES` |
| `date` | `today` | Hanya order dengan `pickup_date` = hari ini (WIB) |

**Response 200** — `data`: array [OrderResource](#orderresource) (memuat `customer` dan `items`).

### `PATCH /admin/outlets/{outletId}/orders/{orderId}/status`

Ubah status pesanan (state machine `BR-01`):

```
MENUNGGU    -> DIPROSES | DIBATALKAN
DIPROSES    -> SIAP_DIAMBIL
SIAP_DIAMBIL-> SELESAI
SELESAI     -> (terminal)
DIBATALKAN  -> (terminal)
```

- Pembatalan oleh staf hanya valid dari `MENUNGGU`; membatalkan dari `DIPROSES`/`SIAP_DIAMBIL`/`SELESAI` → `ORDER_CANNOT_BE_CANCELLED` (bukan `INVALID_STATUS_TRANSITION`). `DIBATALKAN -> DIBATALKAN` tetap `INVALID_STATUS_TRANSITION`.
- Setiap transisi dicatat di `order_status_logs`.

**Body**

| Field | Tipe | Aturan |
|-------|------|--------|
| `status` | string | required, salah satu: `DIPROSES` \| `SIAP_DIAMBIL` \| `SELESAI` \| `DIBATALKAN` |
| `cancel_reason` | string | wajib **jika** `status = DIBATALKAN`, min 5, max 255 |

**Response 200** — `data`: [OrderResource](#orderresource) dengan status baru.

**Error**: 404 `RESOURCE_NOT_FOUND` (order bukan milik outlet ini), 422 `INVALID_STATUS_TRANSITION` / `ORDER_CANNOT_BE_CANCELLED` / `VALIDATION_ERROR`, 403 `FORBIDDEN` / `OUTLET_MISMATCH`.

### `PATCH /admin/outlets/{outletId}/menus/{menuId}/availability`

Toggle stok menu pada satu outlet (**BR-04**).

**Body**: `is_available` — required, boolean.

**Response 200** — `data`:

```json
{ "outlet_id": 1, "menu_id": 5, "is_available": false }
```

**Error**: 404 `RESOURCE_NOT_FOUND` (outlet/menu tidak ada, **atau** menu tidak terdaftar di outlet tersebut), 422 `VALIDATION_ERROR`.

---

## Master Menu — Admin

Wajib Bearer token + role `admin` saja.

### `POST /admin/menus`

Buat menu master baru (**BR-05**). Secara otomatis menu didaftarkan (`is_available: true`) ke **semua** outlet.

**Body**

| Field | Tipe | Aturan |
|-------|------|--------|
| `category_id` | integer | required, harus ada di tabel categories |
| `code` | string | required, max 30, unik di tabel menus |
| `name` | string | required, max 120 |
| `description` | string | opsional |
| `image_url` | string | opsional, harus URL valid, max 255 |
| `base_price` | integer | required, min 1000 (rupiah penuh) |
| `is_active` | boolean | opsional, default `true` |

**Response 201** — `data`: [MenuResource](#menuresource).

### `PUT /admin/menus/{menuId}`

Update menu master. Semua field required di atas menjadi `sometimes` (kirim hanya yang diubah); `code` tetap unik kecuali milik menu ini.

**Response 200** — `data`: [MenuResource](#menuresource). **Error**: 404 `RESOURCE_NOT_FOUND`, 422 `VALIDATION_ERROR`.

### `DELETE /admin/menus/{menuId}`

Hapus menu (soft delete).

**Response 200** — `data: null`. **Error**: 404 `RESOURCE_NOT_FOUND`.

---

## Referensi

Skema bentuk data (`Resource`) yang dipakai di seluruh respons.

### UserResource

```json
{ "id": 1, "name": "Budi", "email": "budi@mail.com", "phone_number": "081234567890", "role": "customer", "outlet_id": null }
```

`outlet_id` hanya terisi untuk barista/admin.

### OutletResource

```json
{ "id": 1, "code": "KKT-01", "name": "KopiKita Gubeng", "location_detail": "Jl. Raya ...", "open_time": "07:00:00", "close_time": "21:00:00", "is_active": true }
```

`is_active` = hasil `isOpenAt(server_time)`, bukan kolom DB.

### CategoryResource

```json
{ "id": 1, "slug": "kopi-susu", "name": "Kopi Susu", "icon": "coffee", "sort_order": 1 }
```

### MenuResource

```json
{ "id": 5, "code": "KS-GULA", "name": "Kopi Susu Gula Aren", "description": "...", "image_url": "https://...", "base_price": 18000, "is_available": true, "category": { ...CategoryResource } }
```

`category` hanya muncul bila relasi di-load (selalu ada pada endpoint katalog & CRUD menu).

### OrderResource

```json
{
  "id": 12,
  "pickup_code": "K7X2M9",
  "pickup_date": "2026-01-01",
  "status": "SIAP_DIAMBIL",
  "total_amount": 48000,
  "customer_note": "Less sugar",
  "cancel_reason": null,
  "cancelled_at": null,
  "created_at": "2026-01-01T09:15:00+07:00",
  "outlet": { ...OutletResource },
  "customer": { ...UserResource },
  "items": [ ...OrderItemResource ]
}
```

- `status` ∈ `MENUNGGU` | `DIPROSES` | `SIAP_DIAMBIL` | `SELESAI` | `DIBATALKAN`.
- `total_amount` rupiah penuh (integer).
- `cancelled_at` dan `created_at` ISO-8601 WIB; `cancelled_at`/`cancel_reason` `null` kecuali status `DIBATALKAN`.
- `customer` hanya dimuat pada endpoint antrean admin.

### OrderItemResource

```json
{ "id": 30, "menu_id": 5, "menu_name": "Kopi Susu Gula Aren", "unit_price": 18000, "quantity": 2, "subtotal": 36000 }
```

`menu_name` dan `unit_price` adalah **snapshot** saat checkout (BR-05), bukan referensi live ke menu.

### Status Pesanan & Transisi

| Status | Arti |
|--------|------|
| `MENUNGGU` | Dibuat pelanggan, menunggu diproses barista |
| `DIPROSES` | Sedang dibuat |
| `SIAP_DIAMBIL` | Bisa diambil, tunjukkan `pickup_code` |
| `SELESAI` | Telah diambil (terminal) |
| `DIBATALKAN` | Dibatalkan (terminal) |

Transisi legal: `MENUNGGU→DIPROSES`, `MENUNGGU→DIBATALKAN`, `DIPROSES→SIAP_DIAMBIL`, `SIAP_DIAMBIL→SELESAI`.
