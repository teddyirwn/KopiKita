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
