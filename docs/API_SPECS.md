# API Spesifikasi — KopiKita Backend

Spesifikasi endpoint API v1 (Laravel + Sanctum). Semua path di bawah relatif terhadap base URL `/api/v1`.

- **Base URL**: `/api/v1`
- **Format**: JSON (`Content-Type: application/json`)
- **Autentikasi**: Bearer token Sanctum (`Authorization: Bearer <token>`), diperoleh dari register/login.
- **Rate limit**: lihat tabel di bawah. Semua pelanggaran mengembalikan `429 TOO_MANY_REQUESTS` (envelope error standar) beserta header `Retry-After`.

| Endpoint                     | Batas                                                                            |
| ---------------------------- | -------------------------------------------------------------------------------- |
| `POST /auth/login`           | 10 request/menit per IP (`throttle:10,1`)                                        |
| `POST /auth/forgot-password` | 5 request/menit per IP **dan** 1 request/60 detik + maks 5 request/jam per email |
| `POST /auth/reset-password`  | 5 request/menit per kombinasi IP + email                                         |
| `PUT /profile/password`      | 5 request/menit per user                                                         |
| `POST /profile/photo`        | 10 request/menit per user                                                        |

## Catatan Perubahan (25 November 2026)

Revisi ini menambah 22 endpoint baru (total 39) dan mengubah beberapa perilaku endpoint lama:

- **Baru** — CRUD outlet (admin), CRUD user (barista penuh + customer baca saja, admin), CRUD kategori (admin).
- **Baru** — Riwayat pesanan: admin lintas outlet, barista hanya outlet miliknya (`GET /admin/orders/history`, `GET /admin/orders/{orderId}`).
- **Baru** — Pengaturan akun untuk semua role: ubah profil (nama, email, nomor HP), foto profil, ganti password.
- **Baru** — Reset password via OTP email untuk semua role, dengan rate limit berlapis.
- **Baru** — Notifikasi WhatsApp otomatis ke pelanggan saat pesanan ditandai `SELESAI` (Fonnte). Tidak ada endpoint baru; ini efek samping dari `PATCH .../status`.
- **Berubah** — `UserResource` mendapat field `profile_photo_url`; envelope sukses mendapat `meta.pagination` untuk endpoint berpaginasi; respons 429 kini memakai kode `TOO_MANY_REQUESTS`.
- **Berubah** — Menu baru didaftarkan ke semua outlet aktif (bukan lagi angka tetap 3 outlet), dan outlet baru otomatis mendapat entri `outlet_menus` untuk semua menu.

## Catatan Perubahan (26 November 2026) — Revisi 1.2

- Reset password menjadi **2 langkah**: endpoint `verify-reset-otp` dihapus; `reset-password` menerima `email`, `otp`, `password`, `password_confirmation`; konsep `reset_token` dan error `RESET_TOKEN_INVALID` dihapus. Total endpoint menjadi **38**.
- Notifikasi WhatsApp dipicu transisi `DIPROSES → SIAP_DIAMBIL` (bukan `SELESAI`), tanpa tabel `whatsapp_notifications`; kegagalan bersifat best-effort dan tercatat di `failed_jobs`. Template pesan baru.

## Catatan Perubahan (27 November 2026) — Revisi 1.3

- Integrasi WhatsApp Fonnte **dibatalkan** dan diganti menjadi **Mobile Push Notification (FCM HTTP v1 API)** dengan target awal Android.
- **Baru** — 2 endpoint manajemen device token (`POST /device-tokens`, `DELETE /device-tokens`) khusus `role: customer`. Total endpoint menjadi **40**.
- Push notification FCM dipicu oleh transisi `DIPROSES → SIAP_DIAMBIL` dan `MENUNGGU → DIBATALKAN` **oleh staf** (`barista`/`admin`). `POST /auth/reset-password` ikut menghapus seluruh `user_device_tokens` milik user.

## Daftar Isi

- [Kontrak Respons](#kontrak-respons)
- [Roles & Middleware](#roles--middleware)
- [Katalog Error Code](#katalog-error-code)
- [Autentikasi](#autentikasi)
- [Reset Password via OTP Email](#reset-password-via-otp-email)
- [Pengaturan Akun (Semua Role)](#pengaturan-akun-semua-role)
- [Device Token — Pelanggan](#device-token--pelanggan)
- [Katalog Publik](#katalog-publik)
- [Pesanan — Pelanggan](#pesanan--pelanggan)
- [Operasional — Barista & Admin (termasuk Riwayat Pesanan)](#operasional--barista--admin)
- [Manajemen Outlet — Admin](#manajemen-outlet--admin)
- [Manajemen User — Admin](#manajemen-user--admin)
- [Manajemen Kategori — Admin](#manajemen-kategori--admin)
- [Master Menu — Admin](#master-menu--admin)
- [Notifikasi Otomatis — Mobile Push Notification (FCM HTTP v1 API)](#notifikasi-otomatis--mobile-push-notification-fcm-http-v1-api)
- [Referensi](#referensi)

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
  "data": {}
}
```

- `meta.server_time`: waktu server zona `Asia/Jakarta`, format ISO-8601.
- `data` dapat berupa `null` (mis. logout, delete menu).

### Paginasi

Endpoint daftar yang berpaginasi (ditandai berpaginasi pada deskripsinya) menerima query `page` (default `1`) dan `per_page` (default `15`, maks `100`), serta menambahkan `meta.pagination`:

```json
"meta": {
  "server_time": "2026-01-01T10:00:00+07:00",
  "pagination": { "current_page": 1, "per_page": 15, "total": 42, "last_page": 3 }
}
```

### Error

```json
{
  "success": false,
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "string",
    "details": {}
  }
}
```

`details` hanya muncul jika ada (opsional).

## Roles & Middleware

| Role       | Keterangan                | Pembatasan tambahan                                                            |
| ---------- | ------------------------- | ------------------------------------------------------------------------------ |
| `customer` | Pelanggan aplikasi mobile | —                                                                              |
| `barista`  | Staf operasional outlet   | Wajib `outlet_id` sesuai `{outletId}` di URL, selain itu `403 OUTLET_MISMATCH` |
| `admin`    | Admin pusat               | Akses semua outlet                                                             |

Registrasi publik selalu menghasilkan `role: customer`. Akun `barista` dibuat dan dikelola oleh admin lewat [Manajemen User](#manajemen-user--admin); akun `admin` dibuat melalui seeder, bukan endpoint publik.

### Ringkasan akses endpoint baru

| Kelompok endpoint                                                    | customer    | barista        | admin                                         |
| -------------------------------------------------------------------- | ----------- | -------------- | --------------------------------------------- |
| Reset password OTP (`/auth/forgot-password`, `/auth/reset-password`) | Ya (publik) | Ya (publik)    | Ya (publik)                                   |
| Pengaturan akun (`/profile*`)                                        | Ya          | Ya             | Ya                                            |
| Device Token Push Notification (`/device-tokens`)                    | Ya          | —              | —                                             |
| Riwayat pesanan (`/admin/orders/history`, `/admin/orders/{orderId}`) | —           | Outlet sendiri | Semua outlet                                  |
| CRUD outlet (`/admin/outlets*`)                                      | —           | —              | Ya                                            |
| CRUD user (`/admin/users*`)                                          | —           | —              | Ya (barista: CRUD penuh; customer: baca saja) |
| CRUD kategori (`/admin/categories*`)                                 | —           | —              | Ya                                            |

## Katalog Error Code

| Code                         | HTTP | Sumber                                                                          |
| ---------------------------- | ---- | ------------------------------------------------------------------------------- |
| `UNAUTHENTICATED`            | 401  | Token tidak ada / tidak valid                                                   |
| `INVALID_CREDENTIALS`        | 401  | Email atau password salah                                                       |
| `ACCOUNT_INACTIVE`           | 403  | Akun dinonaktifkan                                                              |
| `FORBIDDEN`                  | 403  | Role tidak berhak atas endpoint                                                 |
| `OUTLET_MISMATCH`            | 403  | Barista mengakses outlet lain                                                   |
| `VALIDATION_ERROR`           | 422  | Payload gagal validasi (`details` berisi per-field)                             |
| `RESOURCE_NOT_FOUND`         | 404  | Outlet / menu / order tidak ditemukan                                           |
| `PHONE_NUMBER_REQUIRED`      | 422  | Pelanggan belum punya nomor HP saat memesan                                     |
| `OUTLET_CLOSED`              | 422  | Di luar jam operasional outlet                                                  |
| `PICKUP_DATE_INVALID`        | 422  | Tanggal pickup bukan hari ini                                                   |
| `ACTIVE_ORDER_LIMIT_REACHED` | 422  | Sudah ada 3 pesanan aktif                                                       |
| `MAX_QUANTITY_EXCEEDED`      | 422  | Lebih dari 5 porsi per menu                                                     |
| `MENU_UNAVAILABLE`           | 422  | Menu tidak aktif / habis di outlet                                              |
| `ORDER_CANNOT_BE_CANCELLED`  | 422  | Membatalkan order yang tidak lagi `MENUNGGU`                                    |
| `INVALID_STATUS_TRANSITION`  | 422  | Transisi status tidak sesuai state machine                                      |
| `PICKUP_CODE_EXHAUSTED`      | 500  | Gagal membuat kode pickup unik                                                  |
| `TOO_MANY_REQUESTS`          | 429  | Melewati batas rate limit (`details.retry_after_seconds`, header `Retry-After`) |
| `OTP_INVALID`                | 422  | Kode OTP salah, atau tidak ada OTP aktif untuk email tersebut                   |
| `OTP_EXPIRED`                | 422  | Kode OTP lewat 10 menit                                                         |
| `OTP_ATTEMPTS_EXCEEDED`      | 422  | OTP salah 5 kali; OTP dihanguskan, minta OTP baru                               |
| `CURRENT_PASSWORD_INVALID`   | 422  | Password lama salah saat ganti password                                         |
| `USER_NOT_MANAGEABLE`        | 403  | Admin mencoba mengubah/menghapus akun `customer` (baca saja)                    |
| `OUTLET_IN_USE`              | 422  | Outlet tidak bisa dihapus: masih ada pesanan aktif atau staf aktif              |
| `CATEGORY_IN_USE`            | 422  | Kategori tidak bisa dihapus: masih dipakai menu aktif                           |

## Autentikasi

### `POST /auth/register`

Registrasi akun pelanggan. Otomatis `role: customer`, langsung mendapat token.

**Body**

| Field        | Tipe   | Aturan                                                                                        |
| ------------ | ------ | --------------------------------------------------------------------------------------------- |
| name         | string | required, max 100                                                                             |
| email        | string | required, email, max 150, unik                                                                |
| phone_number | string | required, format Indonesia: `08…` / `62…` / `+62…` (regex `^(\+62\|62\|0)8[1-9][0-9]{6,11}$`) |
| password     | string | required, min 8                                                                               |

**Response 201** — `data`:

```json
{
  "token": "1|xxxxxxxx...",
  "user": {
    "id": 1,
    "name": "Budi",
    "email": "budi@mail.com",
    "phone_number": "081234567890",
    "profile_photo_url": null,
    "role": "customer",
    "outlet_id": null
  }
}
```

Error: `VALIDATION_ERROR` (422), termasuk email sudah terdaftar.

### `POST /auth/login`

Login untuk semua role. Token diberi nama `kopikita-{role}`.

Body: `email` (required, email), `password` (required).

**Response 200** — `data`: sama seperti register.

Error:

- 401 `INVALID_CREDENTIALS` — kredensial salah.
- 403 `ACCOUNT_INACTIVE` — akun dinonaktifkan.
- 422 `VALIDATION_ERROR`.
- 429 `TOO_MANY_REQUESTS` — melebihi 10 percobaan/menit.

### `POST /auth/logout` 🔒

Menghapus token yang dipakai pada request ini. Response 200 dengan `data: null`.

### `GET /auth/me` 🔒

Profil pengguna saat ini. Response 200 — `data`: objek `user` (lihat [UserResource](#userresource)).

## Reset Password via OTP Email

Berlaku untuk semua role (customer, barista, admin). Alurnya **dua langkah**:

1. `POST /auth/forgot-password` — server mengirim OTP 6 digit ke email.
2. `POST /auth/reset-password` — OTP + password baru + konfirmasi ditetapkan dalam satu request.

**Aturan keamanan:**

- OTP: 6 digit numerik (`random_int`), disimpan ter-hash, berlaku 10 menit, dan maksimal 5 kali salah (setelah itu `OTP_ATTEMPTS_EXCEEDED` dan OTP hangus). Meminta OTP baru menghanguskan OTP lama (satu OTP aktif per email).
- Anti-enumerasi akun: `forgot-password` selalu membalas 200 dengan pesan yang sama, baik email terdaftar, tidak terdaftar, maupun akun nonaktif. Email hanya dikirim untuk akun yang terdaftar dan aktif. Klien selalu menampilkan toast yang sama dan berpindah ke layar reset, apa pun emailnya.
- Urutan validasi `reset-password`: format password didahulukan (gagal format tidak memakan percobaan OTP); email tanpa OTP aktif → `OTP_INVALID` (seragam, termasuk email tidak terdaftar); lalu kedaluwarsa dan kecocokan OTP.
- Setelah reset berhasil, semua token Sanctum milik user dicabut sehingga perangkat lain harus login ulang.
- Pengiriman email lewat queue (`Mail::queue`) agar respons tidak menunggu SMTP.

### `POST /auth/forgot-password`

Tanpa autentikasi. Rate limit: lihat tabel di bagian atas.

Body: `email` (required, email, max 150).

**Response 200** — selalu sama untuk email apa pun:

```json
{
  "success": true,
  "message": "Jika email terdaftar, kode OTP telah dikirim.",
  "meta": { "server_time": "2026-01-01T10:00:00+07:00" },
  "data": { "expires_in": 600, "resend_after": 60 }
}
```

Error: 422 `VALIDATION_ERROR`, 429 `TOO_MANY_REQUESTS`.

### `POST /auth/reset-password`

Tanpa autentikasi.

**Body**

| Field                 | Tipe   | Aturan                        |
| --------------------- | ------ | ----------------------------- |
| email                 | string | required, email               |
| otp                   | string | required, tepat 6 digit angka |
| password              | string | required, min 8, `confirmed`  |
| password_confirmation | string | required                      |

**Response 200** — `data: null`. Efek samping: password diganti, record OTP dihapus, seluruh token Sanctum dan seluruh `user_device_tokens` milik user dihapus.

Error: 422 `OTP_INVALID` / `OTP_EXPIRED` / `OTP_ATTEMPTS_EXCEEDED` / `VALIDATION_ERROR`, 429 `TOO_MANY_REQUESTS`.

## Pengaturan Akun (Semua Role)

Wajib Bearer token; berlaku untuk `customer`, `barista`, dan `admin` pada akun miliknya sendiri. Field `role` dan `outlet_id` tidak bisa diubah dari sini.

### `PUT /profile` 🔒

Ubah profil.

**Body**

| Field        | Tipe   | Aturan                                                                                                |
| ------------ | ------ | ----------------------------------------------------------------------------------------------------- |
| name         | string | required, max 100                                                                                     |
| email        | string | required, email, max 150, unik (kecuali milik sendiri)                                                |
| phone_number | string | wajib untuk `customer`, opsional untuk barista/admin; format Indonesia (regex sama dengan registrasi) |

Email baru tidak diverifikasi pada MVP; OTP reset password selalu dikirim ke email yang tersimpan saat ini.

**Response 200** — `data`: objek `user` terbaru ([UserResource](#userresource)).

Error: 422 `VALIDATION_ERROR` (termasuk email sudah dipakai atau `customer` mengosongkan `phone_number`).

### `POST /profile/photo` 🔒

Unggah atau ganti foto profil. Request `multipart/form-data` (bukan JSON). Memakai `POST` karena PHP tidak mengurai multipart pada `PUT`.

| Field | Tipe | Aturan                                                                           |
| ----- | ---- | -------------------------------------------------------------------------------- |
| photo | file | required, gambar `jpg`/`jpeg`/`png`/`webp`, maks 2 MB, dimensi maks 4000×4000 px |

File disimpan di disk `public` (`profile-photos/`), nama file diacak, dan file lama otomatis dihapus.

**Response 200** — `data`: objek `user` dengan `profile_photo_url` terisi.

Error: 422 `VALIDATION_ERROR` (bukan gambar / terlalu besar / format tidak didukung).

### `DELETE /profile/photo` 🔒

Hapus foto profil. Response 200 — `data`: objek `user` dengan `profile_photo_url: null`.

### `PUT /profile/password` 🔒

Ganti password saat sudah login.

**Body**

| Field                 | Tipe   | Aturan                                                        |
| --------------------- | ------ | ------------------------------------------------------------- |
| current_password      | string | required, harus cocok dengan password saat ini                |
| password              | string | required, min 8, `confirmed`, berbeda dari `current_password` |
| password_confirmation | string | required                                                      |

**Response 200** — `data: null`. Semua token selain token yang sedang dipakai dicabut.

## Device Token — Pelanggan

Wajib Bearer token dan khusus role `customer` (role `barista`/`admin` ditolak `403 FORBIDDEN`).

### `POST /device-tokens` 🔒

Mendaftarkan atau memperbarui (`upsert`) token FCM perangkat pelanggan untuk menerima push notification status pesanan. Satu akun dapat memiliki banyak token perangkat (`1:N`). Jika `token` yang sama sebelumnya terdaftar pada `user_id` lain (mis. pengguna berganti akun di perangkat yang sama), kepemilikan `user_id` otomatis dipindahkan ke pengguna yang sedang login.

**Body**

| Field    | Tipe   | Aturan                                            |
| -------- | ------ | ------------------------------------------------- |
| token    | string | required, min 10, max 255                         |
| platform | string | required, salah satu: `android` \| `ios`          |

**Response 200**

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

Error: 401 `UNAUTHENTICATED`, 403 `FORBIDDEN` (bukan `customer`), 422 `VALIDATION_ERROR`.

### `DELETE /device-tokens` 🔒

Menghapus token FCM perangkat milik pengguna yang sedang login (dipanggil secara best-effort saat logout). Bersifat idempoten: jika token tidak ditemukan atau sudah terhapus, tetap mengembalikan `200 OK`. Hanya menghapus token yang dimiliki `auth()->id()`.

**Body**

| Field | Tipe   | Aturan                    |
| ----- | ------ | ------------------------- |
| token | string | required, min 10, max 255 |

**Response 200** — `data: null`.

Error: 401 `UNAUTHENTICATED`, 403 `FORBIDDEN` (bukan `customer`), 422 `VALIDATION_ERROR`.

Error: 422 `CURRENT_PASSWORD_INVALID` / `VALIDATION_ERROR`, 429 `TOO_MANY_REQUESTS`.

## Katalog Publik

Endpoint di bawah ini tanpa autentikasi.

### `GET /outlets`

Daftar outlet aktif (kolom DB `is_active = true` dan belum dihapus), urut `id`.

**Response 200** — `data`: array [OutletResource](#outletresource).

```json
{
  "success": true,
  "message": "Daftar outlet berhasil dimuat",
  "meta": { "server_time": "..." },
  "data": [
    {
      "id": 1,
      "code": "KKT-01",
      "name": "KopiKita Gubeng",
      "location_detail": "Jl. ...",
      "open_time": "07:00:00",
      "close_time": "21:00:00",
      "is_active": true
    }
  ]
}
```

Catatan: field `is_active` pada resource dihitung dinamis via `isOpenAt(now)` — `true` hanya jika outlet aktif dan waktu sekarang berada dalam rentang `open_time`–`close_time`. Bukan nilai kolom database.

### `GET /categories`

Daftar semua kategori, urut `sort_order` lalu `id`.

**Response 200** — `data`: array [CategoryResource](#categoryresource).

```json
{
  "id": 1,
  "slug": "kopi-susu",
  "name": "Kopi Susu",
  "icon": "coffee",
  "sort_order": 1
}
```

### `GET /outlets/{outletId}/menus`

Katalog menu aktif milik satu outlet.

**Query params (opsional):**

| Param       | Tipe    | Efek                                          |
| ----------- | ------- | --------------------------------------------- |
| category_id | integer | Filter per kategori                           |
| search      | string  | Filter `name` mengandung teks (LIKE `%teks%`) |

**Response 200** — `data`:

```json
{
  "outlet": {},
  "menus": [
    {
      "id": 5,
      "code": "KS-GULA",
      "name": "Kopi Susu Gula Aren",
      "description": "...",
      "image_url": "https://...",
      "base_price": 18000,
      "is_available": true,
      "category": {}
    }
  ]
}
```

- `base_price` dalam rupiah penuh (integer, bukan satuan sen).
- `is_available` diambil dari pivot `outlet_menus` outlet tersebut.

Error: 404 `RESOURCE_NOT_FOUND` jika outlet tidak ada atau tidak aktif.

## Pesanan — Pelanggan

Semua endpoint wajib Bearer token + role `customer`.

### `GET /orders`

Daftar pesanan milik pelanggan, urut terbaru.

**Query params (opsional):**

| Param   | Nilai     | Efek                                                |
| ------- | --------- | --------------------------------------------------- |
| group   | `active`  | Hanya status `MENUNGGU`, `DIPROSES`, `SIAP_DIAMBIL` |
| group   | `history` | Hanya status `SELESAI`, `DIBATALKAN`                |
| (tanpa) | —         | Semua status                                        |

**Response 200** — `data`: array [OrderResource](#orderresource). `pickup_code` hanya field respons — tidak dipakai sebagai filter query.

### `POST /orders`

Buat pesanan. Aturan bisnis yang ditegakkan server:

- BR-01: akun wajib punya `phone_number`.
- BR-03: maksimal 5 porsi per menu; item duplikat (`menu_id` sama) dijumlahkan sebelum validasi.
- BR-06: pickup harus hari ini; `pickup_code` 6 karakter acak bebas karakter ambigu, unik per `(pickup_date, pickup_code)`.
- Maksimal 3 pesanan aktif per pelanggan.
- Outlet harus aktif dan sedang buka.

**Body**

| Field            | Tipe    | Aturan                                                              |
| ---------------- | ------- | ------------------------------------------------------------------- |
| outlet_id        | integer | required, harus outlet aktif                                        |
| pickup_date      | date    | opsional; jika kosong = sekarang; **harus hari ini** (`YYYY-MM-DD`) |
| customer_note    | string  | opsional, max 500                                                   |
| items            | array   | required, min 1 item                                                |
| items[].menu_id  | integer | required                                                            |
| items[].quantity | integer | required, min 1                                                     |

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

**Error**: 404 `RESOURCE_NOT_FOUND` (outlet tidak ada atau tidak aktif — sama dengan katalog), 422 `PHONE_NUMBER_REQUIRED`, `OUTLET_CLOSED`, `PICKUP_DATE_INVALID`, `ACTIVE_ORDER_LIMIT_REACHED`, `MAX_QUANTITY_EXCEEDED`, `MENU_UNAVAILABLE`, `VALIDATION_ERROR`, 401 `UNAUTHENTICATED`.

Contoh error `MAX_QUANTITY_EXCEEDED`:

```json
{
  "success": false,
  "error": {
    "code": "MAX_QUANTITY_EXCEEDED",
    "message": "Maksimal 5 porsi per menu dalam satu pesanan.",
    "details": {
      "violations": [
        { "menu_id": 5, "requested_quantity": 6, "max_allowed": 5 }
      ]
    }
  }
}
```

### `GET /orders/{orderId}`

Detail pesanan milik pelanggan (order milik pelanggan lain → 404).

**Response 200** — `data`: [OrderResource](#orderresource). Error: 404 `RESOURCE_NOT_FOUND`.

### `POST /orders/{orderId}/cancel`

Batalkan pesanan. Hanya boleh saat status masih `MENUNGGU`.

Body: `cancel_reason` — required, string, min 5, max 255.

**Response 200** — `data`: [OrderResource](#orderresource) dengan `status: DIBATALKAN`, `cancel_reason`, `cancelled_at` terisi.

Error: 404 `RESOURCE_NOT_FOUND`, 422 `ORDER_CANNOT_BE_CANCELLED` (dengan `details.current_status` dan `details.allowed_status_for_cancel`), 422 `VALIDATION_ERROR`.

## Operasional — Barista & Admin

Wajib Bearer token + role `barista` atau `admin`, plus middleware `outlet.access` (barista hanya boleh `{outletId}` miliknya).

### `GET /admin/outlets/{outletId}/orders`

Antrean pesanan outlet, urut `created_at` terlama dulu.

**Query params (opsional):**

| Param  | Nilai                         | Efek                                                    |
| ------ | ----------------------------- | ------------------------------------------------------- |
| status | CSV, mis. `MENUNGGU,DIPROSES` | Filter status; default `MENUNGGU,SIAP_DIAMBIL,DIPROSES` |
| date   | `today`                       | Hanya order dengan `pickup_date` = hari ini (WIB)       |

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

Pembatalan oleh staf hanya valid dari `MENUNGGU`; membatalkan dari `DIPROSES` / `SIAP_DIAMBIL` / `SELESAI` → `ORDER_CANNOT_BE_CANCELLED` (bukan `INVALID_STATUS_TRANSITION`). `DIBATALKAN -> DIBATALKAN` tetap `INVALID_STATUS_TRANSITION`.

Setiap transisi dicatat di `order_status_logs`.

Transisi ke `SIAP_DIAMBIL` maupun `DIBATALKAN` oleh staf (`barista`/`admin`) memicu push notification FCM otomatis ke pelanggan (lihat [Notifikasi Otomatis — Mobile Push Notification](#notifikasi-otomatis--mobile-push-notification-fcm-http-v1-api)). Pengiriman berjalan asinkron setelah transaksi commit dan kegagalannya tidak menggagalkan respons endpoint ini.

**Body**

| Field         | Tipe   | Aturan                                                                          |
| ------------- | ------ | ------------------------------------------------------------------------------- |
| status        | string | required, salah satu: `DIPROSES` \| `SIAP_DIAMBIL` \| `SELESAI` \| `DIBATALKAN` |
| cancel_reason | string | wajib jika `status = DIBATALKAN`, min 5, max 255                                |

**Response 200** — `data`: [OrderResource](#orderresource) dengan status baru.

Error: 404 `RESOURCE_NOT_FOUND` (order bukan milik outlet ini), 422 `INVALID_STATUS_TRANSITION` / `ORDER_CANNOT_BE_CANCELLED` / `VALIDATION_ERROR`, 403 `FORBIDDEN` / `OUTLET_MISMATCH`.

### `PATCH /admin/outlets/{outletId}/menus/{menuId}/availability`

Toggle stok menu pada satu outlet (BR-04).

Body: `is_available` — required, boolean.

**Response 200** — `data`:

```json
{ "outlet_id": 1, "menu_id": 5, "is_available": false }
```

Error: 404 `RESOURCE_NOT_FOUND` (outlet/menu tidak ada, atau menu tidak terdaftar di outlet tersebut), 422 `VALIDATION_ERROR`.

### `GET /admin/orders/history` 🔒

Riwayat pesanan lintas waktu. Wajib role `barista` atau `admin`. Tidak memakai `{outletId}` di path, jadi pembatasan outlet ditegakkan di server:

- **admin**: melihat semua outlet; boleh mempersempit dengan `outlet_id`.
- **barista**: otomatis hanya outlet miliknya. Jika `outlet_id` dikirim dan berbeda dari outlet miliknya → `403 OUTLET_MISMATCH`.

**Query params (opsional, berpaginasi)**

| Param          | Nilai                          | Efek                                                                                 |
| -------------- | ------------------------------ | ------------------------------------------------------------------------------------ |
| outlet_id      | integer                        | Filter outlet (admin saja yang bebas memilih)                                        |
| status         | CSV, mis. `SELESAI,DIBATALKAN` | Default `SELESAI,DIBATALKAN`; semua nilai status valid diterima                      |
| date_from      | `YYYY-MM-DD`                   | `pickup_date` ≥ tanggal ini                                                          |
| date_to        | `YYYY-MM-DD`                   | `pickup_date` ≤ tanggal ini (harus ≥ `date_from`)                                    |
| search         | string                         | Cocok persis dengan `pickup_code`, atau mengandung teks pada nama/nomor HP pelanggan |
| page, per_page | integer                        | Lihat [Paginasi](#paginasi)                                                          |

Urutan: `created_at` terbaru dulu.

**Response 200** — `data`: array [OrderResource](#orderresource) (memuat `outlet`, `customer`, `items`) dan `meta.pagination`.

Error: 403 `OUTLET_MISMATCH` / `FORBIDDEN`, 404 `RESOURCE_NOT_FOUND` (`outlet_id` tidak ada), 422 `VALIDATION_ERROR`.

### `GET /admin/orders/{orderId}` 🔒

Detail satu pesanan untuk staf, termasuk jejak perubahan status. Barista hanya boleh pesanan outlet miliknya.

**Response 200** — `data`: [OrderResource](#orderresource) lengkap dengan `outlet`, `customer`, `items`, dan `status_logs` (lihat [OrderStatusLogResource](#orderstatuslogresource)).

Error: 403 `OUTLET_MISMATCH`, 404 `RESOURCE_NOT_FOUND`.

> **Catatan routing:** daftarkan `/admin/orders/history` sebelum `/admin/orders/{orderId}` agar kata `history` tidak terbaca sebagai `orderId`.

## Manajemen Outlet — Admin

Wajib Bearer token + role `admin`. Resource: [AdminOutletResource](#adminoutletresource). Outlet memakai soft delete.

### `GET /admin/outlets` 🔒

Daftar semua outlet (termasuk yang nonaktif), berpaginasi, urut `id`.

Query params (opsional): `search` (nama atau kode, LIKE), `is_active` (boolean), `page`, `per_page`.

**Response 200** — `data`: array AdminOutletResource.

### `GET /admin/outlets/{outletId}` 🔒

**Response 200** — `data`: AdminOutletResource. Error: 404 `RESOURCE_NOT_FOUND`.

### `POST /admin/outlets` 🔒

**Body**

| Field           | Tipe    | Aturan                                                      |
| --------------- | ------- | ----------------------------------------------------------- |
| code            | string  | required, max 20, unik (termasuk outlet yang sudah dihapus) |
| name            | string  | required, max 100                                           |
| location_detail | string  | required, max 255                                           |
| open_time       | string  | required, format `HH:mm` atau `HH:mm:ss`                    |
| close_time      | string  | required, format jam, harus setelah `open_time`             |
| is_active       | boolean | opsional, default `true`                                    |

Efek samping: entri `outlet_menus` dibuat untuk semua menu yang belum dihapus dengan `is_available: true`.

**Response 201** — `data`: AdminOutletResource. Error: 422 `VALIDATION_ERROR`.

### `PUT /admin/outlets/{outletId}` 🔒

Semua field di atas menjadi `sometimes` (kirim hanya yang diubah); `code` tetap unik kecuali milik outlet ini.

- Jam buka/tutup baru berlaku untuk pesanan baru (validasi `OUTLET_CLOSED` memakai jam outlet).
- `is_active: false` menyembunyikan outlet dari katalog publik dan menolak pesanan baru. Pesanan yang sudah berjalan tetap dapat diproses barista sampai selesai.

**Response 200** — `data`: AdminOutletResource. Error: 404 `RESOURCE_NOT_FOUND`, 422 `VALIDATION_ERROR`.

### `DELETE /admin/outlets/{outletId}` 🔒

Soft delete. Ditolak jika outlet masih punya pesanan aktif (`MENUNGGU`/`DIPROSES`/`SIAP_DIAMBIL`) atau staf aktif (`users.is_active = true`).

**Response 200** — `data: null`.

Error: 404 `RESOURCE_NOT_FOUND`, 422 `OUTLET_IN_USE`:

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

## Manajemen User — Admin

Wajib Bearer token + role `admin`. Resource: [AdminUserResource](#adminuserresource).

**Aturan cakupan:**

| Role target | Daftar & detail         | Tambah | Ubah                      | Hapus                     |
| ----------- | ----------------------- | ------ | ------------------------- | ------------------------- |
| `barista`   | Ya                      | Ya     | Ya                        | Ya (soft delete)          |
| `customer`  | Ya (baca saja)          | —      | 403 `USER_NOT_MANAGEABLE` | 403 `USER_NOT_MANAGEABLE` |
| `admin`     | Tidak ditampilkan (404) | —      | —                         | —                         |

### `GET /admin/users` 🔒

Daftar akun `customer` dan `barista`, berpaginasi, urut `created_at` terbaru.

**Query params (opsional)**

| Param          | Nilai                   | Efek                                 |
| -------------- | ----------------------- | ------------------------------------ |
| role           | `customer` \| `barista` | Filter role                          |
| outlet_id      | integer                 | Filter barista per outlet            |
| is_active      | boolean                 | Filter status akun                   |
| search         | string                  | LIKE pada nama, email, atau nomor HP |
| page, per_page | integer                 | Lihat [Paginasi](#paginasi)          |

**Response 200** — `data`: array AdminUserResource.

### `GET /admin/users/{userId}` 🔒

**Response 200** — `data`: AdminUserResource. Error: 404 `RESOURCE_NOT_FOUND` (termasuk jika `userId` adalah akun admin).

### `POST /admin/users` 🔒

Membuat akun barista. Role selalu `barista`; field `role` tidak diterima (jika dikirim selain `barista` → `VALIDATION_ERROR`).

**Body**

| Field        | Tipe    | Aturan                                                            |
| ------------ | ------- | ----------------------------------------------------------------- |
| name         | string  | required, max 100                                                 |
| email        | string  | required, email, max 150, unik (termasuk akun yang sudah dihapus) |
| phone_number | string  | opsional, format Indonesia                                        |
| password     | string  | required, min 8                                                   |
| outlet_id    | integer | required, harus outlet aktif dan belum dihapus                    |
| is_active    | boolean | opsional, default `true`                                          |

**Response 201** — `data`: AdminUserResource. Error: 422 `VALIDATION_ERROR`.

### `PUT /admin/users/{userId}` 🔒

Mengubah akun barista. Semua field `sometimes`; `password` opsional (min 8) untuk mengganti password barista.

Token barista dicabut otomatis jika `password` diganti, `is_active` menjadi `false`, atau `outlet_id` berubah.

**Response 200** — `data`: AdminUserResource.

Error: 403 `USER_NOT_MANAGEABLE` (target `customer`), 404 `RESOURCE_NOT_FOUND`, 422 `VALIDATION_ERROR`.

### `DELETE /admin/users/{userId}` 🔒

Soft delete barista dan cabut seluruh tokennya. `order_status_logs` yang pernah dibuat barista itu tetap utuh.

**Response 200** — `data: null`. Error: 403 `USER_NOT_MANAGEABLE`, 404 `RESOURCE_NOT_FOUND`.

## Manajemen Kategori — Admin

Wajib Bearer token + role `admin`. Daftar kategori tetap memakai `GET /categories` (publik). Kategori memakai soft delete; resource: [CategoryResource](#categoryresource).

### `POST /admin/categories` 🔒

**Body**

| Field      | Tipe    | Aturan                                                                                           |
| ---------- | ------- | ------------------------------------------------------------------------------------------------ |
| name       | string  | required, max 100, unik                                                                          |
| slug       | string  | opsional, max 100, huruf kecil/angka/tanda hubung, unik; jika kosong dibuat otomatis dari `name` |
| icon       | string  | opsional, max 100 (identifier ikon, mis. `coffee`)                                               |
| sort_order | integer | opsional, min 0; default = urutan terakhir + 1                                                   |

**Response 201** — `data`: CategoryResource. Error: 422 `VALIDATION_ERROR`.

### `PUT /admin/categories/{categoryId}` 🔒

Semua field `sometimes`; `name` dan `slug` tetap unik kecuali milik kategori ini.

**Response 200** — `data`: CategoryResource. Error: 404 `RESOURCE_NOT_FOUND`, 422 `VALIDATION_ERROR`.

### `DELETE /admin/categories/{categoryId}` 🔒

Soft delete. Ditolak jika masih ada menu yang belum dihapus pada kategori ini.

**Response 200** — `data: null`.

Error: 404 `RESOURCE_NOT_FOUND`, 422 `CATEGORY_IN_USE` (dengan `details.menu_count`).

## Master Menu — Admin

Wajib Bearer token + role `admin` saja.

### `POST /admin/menus`

Buat menu master baru (BR-05). Secara otomatis menu didaftarkan (`is_available: true`) ke semua outlet aktif.

**Body**

| Field       | Tipe    | Aturan                                    |
| ----------- | ------- | ----------------------------------------- |
| category_id | integer | required, harus ada di tabel `categories` |
| code        | string  | required, max 30, unik di tabel `menus`   |
| name        | string  | required, max 120                         |
| description | string  | opsional                                  |
| image_url   | string  | opsional, harus URL valid, max 255        |
| base_price  | integer | required, min 1000 (rupiah penuh)         |
| is_active   | boolean | opsional, default `true`                  |

**Response 201** — `data`: [MenuResource](#menuresource).

### `PUT /admin/menus/{menuId}`

Update menu master. Semua field required di atas menjadi `sometimes` (kirim hanya yang diubah); `code` tetap unik kecuali milik menu ini.

**Response 200** — `data`: [MenuResource](#menuresource). Error: 404 `RESOURCE_NOT_FOUND`, 422 `VALIDATION_ERROR`.

### `DELETE /admin/menus/{menuId}`

Hapus menu (soft delete).

**Response 200** — `data: null`. Error: 404 `RESOURCE_NOT_FOUND`.

## Notifikasi Otomatis — Mobile Push Notification (FCM HTTP v1 API)

Tidak ada endpoint pengiriman manual; ini perilaku sisi server yang dipicu `PATCH /admin/outlets/{outletId}/orders/{orderId}/status` oleh staf (`barista`/`admin`). Target MVP adalah Android terlebih dahulu (field `platform` sudah mendukung `android|ios`; setup sertifikat APNs iOS pasca-MVP).

**Aturan**

- Hanya dua transisi oleh staf yang mengirim push notification:
  1. `DIPROSES → SIAP_DIAMBIL`
  2. `MENUNGGU → DIBATALKAN` (khusus pembatalan oleh barista/admin; pembatalan mandiri pelanggan lewat `POST /orders/{orderId}/cancel` **tidak** memicu push notification).
  `MENUNGGU → DIPROSES` dan `SIAP_DIAMBIL → SELESAI` tidak mengirim notifikasi.
- Dikirim lewat queue job (`SendOrderStatusPush`) yang didispatch setelah transaksi commit (`afterCommit`). Gagal kirim tidak membatalkan perubahan status dan tidak mengubah respons API.
- Idempoten: kedua transisi pemicu saling eksklusif dan masing-masing hanya dapat sukses sekali per pesanan (state machine + `lockForUpdate`). Retry job hanya terjadi pada kegagalan transien; jendela duplikat sempit akibat crash worker diterima (best-effort). `retry_after` queue wajib lebih besar dari timeout job (`90 > 30`).
- Retry: 3 percobaan dengan backoff 30 detik, 2 menit, 5 menit; timeout HTTP 15 detik; timeout job 30 detik.
- Target diambil dari tabel `user_device_tokens` milik `orders.customer_id` (`1:N` multi-device). Pelanggan tanpa device token dilewati dan dicatat di log aplikasi (tanpa retry).
- Auto-prune token: jika FCM membalas error `UNREGISTERED` (HTTP 404) atau token invalid, baris token terkait langsung dihapus dari `user_device_tokens` tanpa retry.
- Kegagalan akhir pada error transien tercatat otomatis di `failed_jobs` (queue driver `database`; payload memuat `order_id`). Tidak ada tabel log khusus dan tidak ada pesan error ke pelanggan.

**Panggilan ke FCM HTTP v1 API**

```http
POST https://fcm.googleapis.com/v1/projects/{FCM_PROJECT_ID}/messages:send
Authorization: Bearer <oauth2_service_account_token>
Content-Type: application/json
```

Token akses OAuth2 (`https://www.googleapis.com/auth/firebase.messaging`) diperoleh dari kredensial Service Account JSON (`FCM_CREDENTIALS_PATH`) dan di-cache ±50 menit.

**Contoh Payload `SIAP_DIAMBIL` (`ORDER_READY`)**

```json
{
  "message": {
    "token": "fcm_eXaMpLeToKeN9876543210",
    "notification": {
      "title": "Pesanan K7P9M2 Siap Diambil!",
      "body": "KopiKita Sudirman Plaza · 2× Es Kopi Susu Gula Aren, 1× Smoked Beef & Cheese Sandwich · Total Rp 72.000 (bayar di kasir)"
    },
    "data": {
      "type": "ORDER_READY",
      "order_id": "104",
      "pickup_code": "K7P9M2",
      "status": "SIAP_DIAMBIL",
      "outlet_name": "KopiKita Sudirman Plaza"
    },
    "android": {
      "priority": "HIGH",
      "notification": {
        "channel_id": "kopikita_orders"
      }
    }
  }
}
```

**Contoh Payload `DIBATALKAN` oleh Staf (`ORDER_CANCELLED`)**

```json
{
  "message": {
    "token": "fcm_eXaMpLeToKeN9876543210",
    "notification": {
      "title": "Pesanan K7P9M2 Dibatalkan",
      "body": "KopiKita Sudirman Plaza: Stok bahan sedang habis"
    },
    "data": {
      "type": "ORDER_CANCELLED",
      "order_id": "104",
      "pickup_code": "K7P9M2",
      "status": "DIBATALKAN",
      "outlet_name": "KopiKita Sudirman Plaza",
      "cancel_reason": "Stok bahan sedang habis"
    },
    "android": {
      "priority": "HIGH",
      "notification": {
        "channel_id": "kopikita_orders"
      }
    }
  }
}
```

- `{ringkasan_item}` menggunakan `menu_name_snapshot` (BR-05, bukan nama menu live).
- `{total_amount}` menggunakan `number_format(total, 0, ',', '.')` → `72.000`.
- Seluruh nilai di dalam `data` bertipe `string` sesuai spesifikasi FCM HTTP v1.

**Konfigurasi `.env`**

| Variabel               | Contoh                                   | Keterangan                                                     |
| ---------------------- | ---------------------------------------- | -------------------------------------------------------------- |
| `FCM_ENABLED`          | `true`                                   | `false` menonaktifkan pengiriman (mis. di lokal/CI)            |
| `FCM_PROJECT_ID`       | `kopikita-preorder`                      | Project ID Firebase                                            |
| `FCM_CREDENTIALS_PATH` | `storage/app/firebase-credentials.json`  | Path file JSON Service Account Firebase (jangan di-commit)     |
| `FCM_BASE_URL`         | `https://fcm.googleapis.com`             | Dipisah agar mudah di-fake di test                             |

## Referensi

Skema bentuk data (`Resource`) yang dipakai di seluruh respons.

### UserResource

```json
{
  "id": 1,
  "name": "Budi",
  "email": "budi@mail.com",
  "phone_number": "081234567890",
  "profile_photo_url": "https://.../storage/profile-photos/1-a8f3.jpg",
  "role": "customer",
  "outlet_id": null
}
```

- `outlet_id` hanya terisi untuk barista.
- `profile_photo_url` berisi URL absolut foto profil, atau `null` jika belum ada.
- `phone_number` wajib untuk `customer`, boleh `null` untuk barista/admin.

### AdminUserResource

Dipakai endpoint [Manajemen User](#manajemen-user--admin). Memperluas UserResource.

```json
{
  "id": 7,
  "name": "Sari",
  "email": "sari@kopikita.test",
  "phone_number": null,
  "profile_photo_url": null,
  "role": "barista",
  "outlet_id": 1,
  "is_active": true,
  "outlet": { "id": 1, "code": "OUT-01", "name": "KopiKita Sudirman Plaza" },
  "created_at": "2026-01-01T09:00:00+07:00"
}
```

`outlet` bernilai `null` untuk customer.

### AdminOutletResource

Dipakai endpoint [Manajemen Outlet](#manajemen-outlet--admin). Berbeda dari OutletResource publik: `is_active` di sini adalah nilai kolom DB, sedangkan status buka sesaat ada di `is_open_now`.

```json
{
  "id": 1,
  "code": "OUT-01",
  "name": "KopiKita Sudirman Plaza",
  "location_detail": "Lobby Utara, Gedung Sudirman Plaza",
  "open_time": "07:00:00",
  "close_time": "17:00:00",
  "is_active": true,
  "is_open_now": true,
  "created_at": "2026-01-01T08:00:00+07:00"
}
```

### OutletResource

```json
{
  "id": 1,
  "code": "KKT-01",
  "name": "KopiKita Gubeng",
  "location_detail": "Jl. Raya ...",
  "open_time": "07:00:00",
  "close_time": "21:00:00",
  "is_active": true
}
```

`is_active` = hasil `isOpenAt(server_time)`, bukan kolom DB.

### CategoryResource

```json
{
  "id": 1,
  "slug": "kopi-susu",
  "name": "Kopi Susu",
  "icon": "coffee",
  "sort_order": 1
}
```

### MenuResource

```json
{
  "id": 5,
  "code": "KS-GULA",
  "name": "Kopi Susu Gula Aren",
  "description": "...",
  "image_url": "https://...",
  "base_price": 18000,
  "is_available": true,
  "category": {}
}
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
  "outlet": {},
  "customer": {},
  "items": []
}
```

- `status` ∈ `MENUNGGU` | `DIPROSES` | `SIAP_DIAMBIL` | `SELESAI` | `DIBATALKAN`.
- `total_amount` rupiah penuh (integer).
- `cancelled_at` dan `created_at` ISO-8601 WIB; `cancelled_at`/`cancel_reason` `null` kecuali status `DIBATALKAN`.
- `customer` hanya dimuat pada endpoint antrean dan riwayat admin.
- `status_logs` hanya dimuat pada `GET /admin/orders/{orderId}`.

### OrderItemResource

```json
{
  "id": 30,
  "menu_id": 5,
  "menu_name": "Kopi Susu Gula Aren",
  "unit_price": 18000,
  "quantity": 2,
  "subtotal": 36000
}
```

`menu_name` dan `unit_price` adalah snapshot saat checkout (BR-05), bukan referensi live ke menu.

### OrderStatusLogResource

```json
{
  "id": 88,
  "from_status": "DIPROSES",
  "to_status": "SIAP_DIAMBIL",
  "changed_by": { "id": 7, "name": "Sari", "role": "barista" },
  "changed_at": "2026-01-01T09:20:00+07:00"
}
```

`from_status` bernilai `null` pada log pertama (pesanan dibuat).

### Status Pesanan & Transisi

| Status         | Arti                                        |
| -------------- | ------------------------------------------- |
| `MENUNGGU`     | Dibuat pelanggan, menunggu diproses barista |
| `DIPROSES`     | Sedang dibuat                               |
| `SIAP_DIAMBIL` | Bisa diambil, tunjukkan `pickup_code`       |
| `SELESAI`      | Telah diambil (terminal)                    |
| `DIBATALKAN`   | Dibatalkan (terminal)                       |

Transisi legal: `MENUNGGU→DIPROSES`, `MENUNGGU→DIBATALKAN`, `DIPROSES→SIAP_DIAMBIL`, `SIAP_DIAMBIL→SELESAI`.
