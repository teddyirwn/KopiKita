# KopiKita Backend API (Laravel 12 + Sanctum)

RESTful API untuk layanan pemesanan minuman dan makanan berbasis _pickup_ (ambil di tempat) multi-outlet KopiKita. Mendukung autentikasi berbasis token (Laravel Sanctum), kontrol akses berbasis peran dan outlet (RBAC), pengelolaan katalog serta stok per outlet, pemesanan pelanggan dengan _snapshot_ harga, serta antrean barista FIFO dengan _state machine_ status pesanan.

---

## 1. Prasyarat Sistem

- **PHP** >= 8.2 (ekstensi: `pdo_mysql`, `mbstring`, `openssl`, `tokenizer`, `xml`, `ctype`, `json`, `bcmath`)
- **Composer** >= 2.x
- **MySQL / MariaDB** (Laragon, XAMPP, atau Docker)
- **Postman / Insomnia / cURL** untuk pengujian endpoint

---

## 2. Cara Instalasi & Menjalankan Server Lokal

1. **Masuk ke direktori `backend`:**

   ```bash
   cd backend
   ```

2. **Instal dependensi PHP:**

   ```bash
   composer install
   ```

3. **Salin file konfigurasi `.env` dan generate application key:**

   ```bash
   cp .env.example .env
   php artisan key:generate
   ```

4. **Konfigurasi koneksi database pada file `.env`:**
   Sesuaikan kredensial MySQL lokal Anda:

   ```env
   APP_NAME="KopiKita API"
   APP_TIMEZONE=Asia/Jakarta

   DB_CONNECTION=mysql
   DB_HOST=127.0.0.1
   DB_PORT=3306
   DB_DATABASE=kopiKita
   DB_USERNAME=root
   DB_PASSWORD=
   ```

5. **Jalankan migrasi database dan isi data awal (_seeder_):**

   ```bash
   php artisan migrate:fresh --seed
   ```

6. **Jalankan server pengembangan lokal:**
   ```bash
   php artisan serve
   ```
   API dapat diakses melalui base URL: `http://127.0.0.1:8000/api/v1`

---

## 3. Menjalankan Automated Feature Tests

Seluruh aturan bisnis (`BR-01` s.d. `BR-07`) diuji secara otomatis menggunakan PHPUnit:

```bash
php artisan test
```

---

## 4. Akun Default Seeder

Semua akun bawaan hasil seeder menggunakan kata sandi **`password`**:

| Role         | Nama               | Email                            | Nomor HP       | Penugasan Outlet      |
| :----------- | :----------------- | :------------------------------- | :------------- | :-------------------- |
| **Admin**    | Admin KopiKita     | `admin@kopikita.test`            | `081200000001` | Semua Outlet          |
| **Barista**  | Barista Sudirman   | `barista.sudirman@kopikita.test` | `081200000002` | Outlet 1 (Sudirman)   |
| **Barista**  | Barista Ahmad Yani | `barista.ayani@kopikita.test`    | `081200000003` | Outlet 2 (Ahmad Yani) |
| **Customer** | Pelanggan Satu     | `customer1@kopikita.test`        | `081234567890` | -                     |

---

## 5. Daftar Endpoint Utama (`/api/v1`)

### Autentikasi & Profil

| Method | Endpoint         | Akses  | Keterangan                                       |
| :----- | :--------------- | :----- | :----------------------------------------------- |
| `POST` | `/auth/register` | Publik | Registrasi pelanggan baru (wajib `phone_number`) |
| `POST` | `/auth/login`    | Publik | Login dan mendapatkan Bearer Token Sanctum       |
| `GET`  | `/auth/me`       | Auth   | Mengambil profil pengguna yang sedang login      |
| `POST` | `/auth/logout`   | Auth   | Menghapus token akses aktif                      |

### Katalog Publik

| Method | Endpoint                    | Akses  | Keterangan                                                 |
| :----- | :-------------------------- | :----- | :--------------------------------------------------------- |
| `GET`  | `/outlets`                  | Publik | Daftar outlet aktif & status jam buka (`is_open_now`)      |
| `GET`  | `/categories`               | Publik | Daftar kategori menu                                       |
| `GET`  | `/outlets/{outletId}/menus` | Publik | Daftar menu pada outlet tertentu (`?category_id=&search=`) |

### Pesanan Pelanggan

| Method | Endpoint                   | Akses    | Keterangan                                                   |
| :----- | :------------------------- | :------- | :----------------------------------------------------------- |
| `GET`  | `/orders`                  | Customer | Daftar pesanan milik pelanggan (`?group=active` / `history`) |
| `POST` | `/orders`                  | Customer | Membuat pesanan baru (`BR-01`, `BR-04`–`BR-07`)              |
| `GET`  | `/orders/{orderId}`        | Customer | Detail pesanan & rincian item                                |
| `POST` | `/orders/{orderId}/cancel` | Customer | Membatalkan pesanan berstatus `MENUNGGU` (`BR-03`)           |

### Operasional Barista & Admin

| Method   | Endpoint                                                | Akses          | Keterangan                                         |
| :------- | :------------------------------------------------------ | :------------- | :------------------------------------------------- |
| `GET`    | `/admin/outlets/{outletId}/orders`                      | Barista, Admin | Antrean pesanan FIFO + kontak HP (`?status=`)      |
| `PATCH`  | `/admin/outlets/{outletId}/orders/{orderId}/status`     | Barista, Admin | Transisi status _state machine_ (`BR-02`, `BR-03`) |
| `PATCH`  | `/admin/outlets/{outletId}/menus/{menuId}/availability` | Barista, Admin | Toggle stok menu per outlet (`BR-04`)              |
| `PATCH`  | `/admin/outlets/{outletId}`                             | Admin          | Memperbarui informasi & jam operasional outlet     |
| `POST`   | `/admin/menus`                                          | Admin          | Menambah master menu baru (`BR-05`)                |
| `PUT`    | `/admin/menus/{menuId}`                                 | Admin          | Memperbarui data/harga master menu (`BR-05`)       |
| `DELETE` | `/admin/menus/{menuId}`                                 | Admin          | Menghapus master menu (_soft delete_)              |

---

## 6. Contoh Request API

> **Catatan Header Wajib:** Selalu sertakan header `Accept: application/json` dan `Content-Type: application/json` pada setiap request. Untuk endpoint terproteksi, tambahkan `Authorization: Bearer <token>`.

### A. Login Pengguna

```http
POST /api/v1/auth/login
Content-Type: application/json
Accept: application/json

{
  "email": "customer1@kopikita.test",
  "password": "password"
}
```

**Respons (`200 OK`):**

```json
{
  "success": true,
  "message": "Login berhasil",
  "data": {
    "token": "1|xYzAbCdEfGhIjKlMnOpQrStUvWxYz...",
    "user": {
      "id": 4,
      "name": "Pelanggan Satu",
      "email": "customer1@kopikita.test",
      "phone_number": "081234567890",
      "role": "customer",
      "outlet_id": null
    }
  }
}
```

### B. Melihat Katalog Menu Per Outlet

```http
GET /api/v1/outlets/1/menus?category_id=1&search=aren
Accept: application/json
```

### C. Membuat Pesanan Baru (Pelanggan)

```http
POST /api/v1/orders
Authorization: Bearer <customer_token>
Content-Type: application/json
Accept: application/json

{
  "outlet_id": 1,
  "customer_note": "Less ice, gula normal",
  "items": [
    { "menu_id": 1, "quantity": 2 },
    { "menu_id": 7, "quantity": 1 }
  ]
}
```

**Respons (`201 Created`):**

```json
{
  "success": true,
  "message": "Pesanan berhasil dibuat",
  "data": {
    "id": 6,
    "pickup_code": "KK-001",
    "pickup_date": "2026-11-23",
    "status": "MENUNGGU",
    "total_amount": 59000,
    "customer_note": "Less ice, gula normal",
    "items": [
      {
        "id": 10,
        "menu_id": 1,
        "menu_name": "Es Kopi Susu Gula Aren",
        "unit_price": 22000,
        "quantity": 2,
        "subtotal": 44000
      }
    ]
  }
}
```

### D. Membatalkan Pesanan (Pelanggan)

Hanya berhasil jika status pesanan masih `MENUNGGU`:

```http
POST /api/v1/orders/6/cancel
Authorization: Bearer <customer_token>
Content-Type: application/json
Accept: application/json

{
  "cancel_reason": "Salah memilih cabang outlet"
}
```

### E. Melihat Antrean Barista FIFO & Update Status Pesanan

```http
GET /api/v1/admin/outlets/1/orders
Authorization: Bearer <barista_token>
Accept: application/json
```

**Memperbarui Status Pesanan (`MENUNGGU` -> `DIPROSES` -> `SIAP_DIAMBIL` -> `SELESAI`):**

```http
PATCH /api/v1/admin/outlets/1/orders/6/status
Authorization: Bearer <barista_token>
Content-Type: application/json
Accept: application/json

{
  "status": "DIPROSES"
}
```

### F. Toggle Ketersediaan Stok Menu Per Outlet (Barista / Admin)

```http
PATCH /api/v1/admin/outlets/1/menus/10/availability
Authorization: Bearer <barista_token>
Content-Type: application/json
Accept: application/json

{
  "is_available": true
}
```

### G. Format Respons Error Standar

Seluruh kegagalan validasi maupun pelanggaran aturan bisnis dikembalikan dengan format terstruktur:

```json
{
  "success": false,
  "error": {
    "code": "OUTLET_CLOSED",
    "message": "Outlet KopiKita Sudirman sedang tutup. Jam operasional: 07:00:00 - 17:00:00 WIB."
  }
}
```
