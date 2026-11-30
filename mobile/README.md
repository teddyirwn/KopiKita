# KopiKita Mobile (Flutter)

Aplikasi pelanggan pre-order KopiKita berbasis Flutter (`com.kopikita.mobile`) untuk 3 outlet perkantoran (`OUT-01` Sudirman Plaza, `OUT-02` Kuningan Tower, dan `OUT-03` SCBD Hub).

## Fitur Utama

- **Autentikasi Pelanggan & Lupa Password OTP (`MOB-01`, `MOB-06`):** Login, registrasi (wajib nomor HP Indonesia), penolakan akun staf (`barista`/`admin`) agar hanya masuk di Dashboard Web, serta reset password 2 langkah via OTP 6 digit email (`BR-09`).
- **Pilih Outlet & Katalog Menu (`MOB-02`):** Daftar 3 outlet dengan jam operasional `07.00–17.00 WIB` (`BR-07`), pencarian menu, filter 4 kategori, dan status ketersediaan stok per outlet (`BR-04`).
- **Keranjang & Checkout Pre-Order (`MOB-03`, `MOB-04`):** Keranjang *single-outlet*, batas maksimal 5 porsi per menu (`BR-03`), maksimal 3 pesanan aktif, catatan barista, dan tiket kode pengambilan 6 karakter unik (`BR-06`).
- **Pantau Status, Riwayat, & Pembatalan (`MOB-05`):** Stepper 4 tahap (`MENUNGGU` → `DIPROSES` → `SIAP_DIAMBIL` → `SELESAI` / `DIBATALKAN`), auto-polling 5–10 detik, pembatalan pelanggan khusus status `MENUNGGU` (`BR-01`), dan tab riwayat pesanan.
- **Pengaturan Akun (`MOB-06`):** Ubah nama/email/nomor HP, unggah/hapus foto profil (maks. 2 MB), ubah kata sandi, dan toggle Mode Terang/Gelap.
- **Push Notification FCM & Deep-Link (`MOB-07`):** Registrasi otomatis device token ke `POST /api/v1/device-tokens`, heads-up banner di foreground pada channel `kopikita_orders` (`Status Pesanan`) + refresh instan, deep-link langsung ke `OrderTicketScreen` saat notifikasi diketuk (foreground/background/terminated), dan pelepasan token otomatis saat logout (`DELETE /api/v1/device-tokens`).

---

## Prasyarat

- **Flutter SDK:** `>= 3.44.0` (Dart SDK `^3.12.2`)
- **JDK:** Java 17 (wajib untuk Android Gradle Plugin 9 & *core library desugaring*)
- **Android SDK / Perangkat Target:**
  - **HP Android fisik** dengan *USB Debugging* aktif dan Google Play Services *(direkomendasikan untuk uji push notification nyata)*, serta **`adb` (`platform-tools`)** tersedia di `PATH`, **atau**
  - **Android Emulator** dengan system image **Google Play** (Android 13 / API 33+ agar prompt izin `POST_NOTIFICATIONS` dan FCM nyata dapat diuji)
- **Opsional:** Chrome (target Web) atau Windows Desktop

Cek perangkat yang terdeteksi sebelum menjalankan aplikasi:

```bash
flutter devices
```

---

## Instalasi Dependensi

```bash
cd mobile
flutter pub get
```

---

## Konfigurasi Environment (`--dart-define`)

Aplikasi membaca konfigurasi runtime melalui `--dart-define` (didefinisikan di `lib/core/config/app_config.dart`):

| Variabel | Default | Keterangan |
| :--- | :--- | :--- |
| `API_BASE_URL` | `http://localhost:4010/api/v1` | URL dasar API KopiKita (Backend Laravel atau Mock API). |
| `USE_MOCK_API` | `false` | Set `true` untuk menjalankan mode offline *in-app mock* tanpa server eksternal. |

### Memilih Host `API_BASE_URL` Sesuai Perangkat

| Perangkat Target | Host untuk Backend Laravel (`:8000`) | Host untuk Mock API (`:4010`) |
| :--- | :--- | :--- |
| **Android Emulator** | `http://10.0.2.2:8000/api/v1` | `http://10.0.2.2:4010/api/v1` |
| **HP Android Fisik via USB (`adb reverse`)** | `http://localhost:8000/api/v1` *(setelah `adb reverse tcp:8000 tcp:8000`)* | `http://localhost:4010/api/v1` *(setelah `adb reverse tcp:4010 tcp:4010`)* |
| **HP Android Fisik via Wi-Fi LAN** | `http://<IP_LAN_PC>:8000/api/v1` | `http://<IP_LAN_PC>:4010/api/v1` |
| **Chrome (Web) / Windows Desktop** | `http://localhost:8000/api/v1` | `http://localhost:4010/api/v1` |

---

## Cara Menjalankan Aplikasi

### Mode 1 — Terhubung ke Backend Laravel (`backend/`) *(Direkomendasikan)*

1. **Siapkan database & jalankan Backend Laravel** (di 2 terminal terpisah pada folder `backend/`):
   - Pastikan `backend/.env` sudah terkonfigurasi (`APP_KEY` terisi lewat `php artisan key:generate`, koneksi MySQL aktif) dan migrasi terbaru sudah dijalankan:
     ```bash
     cd backend
     # Instalasi awal / reset penuh:
     php artisan migrate:fresh --seed

     # Atau setelah git pull (agar data lama tetap aman):
     php artisan migrate
     ```
     > **Penting:** Jika migrasi terbaru belum dijalankan (misalnya kolom `users.deleted_at` atau tabel `user_device_tokens` belum ada), login dari aplikasi mobile akan gagal dengan **HTTP 500**. Cek status migrasi dengan `php artisan migrate:status`.
   - **Terminal 1 — Server API Laravel:**
     ```bash
     cd backend
     php artisan serve --host=0.0.0.0 --port=8000
     ```
   - **Terminal 2 — Queue Worker** *(wajib untuk pengujian push notification FCM `API-12`)*:
     ```bash
     cd backend
     php artisan queue:work
     ```
     > **Penting:** Setiap kali mengubah `backend/.env` atau `php.ini`, hentikan (`Ctrl+C`) lalu jalankan ulang **kedua** terminal tersebut karena `queue:work` menyimpan konfigurasi di memori.

2. **(Opsional, untuk uji end-to-end dengan Barista) Jalankan Dashboard Web (`web/`)** di terminal terpisah:
   ```bash
   cd web
   npm install
   cp .env.example .env
   # Pastikan VITE_API_BASE_URL=http://localhost:8000/api/v1
   npm run dev
   ```

3. **Jalankan aplikasi mobile sesuai perangkat target:**
   - **Android Emulator:**
     ```bash
     cd mobile
     flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
     ```
   - **HP Android Fisik via Kabel USB (paling praktis & stabil):**
     1. Aktifkan **Developer Options** dan **USB Debugging** di HP Android *(untuk Xiaomi/Redmi/POCO, aktifkan juga **Instal via USB**)*.
     2. Sambungkan kabel USB dalam kondisi layar HP terbuka, lalu pastikan HP sudah berstatus **`device`** (bukan `unauthorized`):
        ```bash
        adb devices
        ```
        *(Jika muncul `unauthorized`, lihat bagian Troubleshooting di bawah.)*
     3. Aktifkan *port forwarding* USB *(wajib diulang setiap kali kabel USB dicabut-colok atau HP di-restart)*:
        ```bash
        adb reverse tcp:8000 tcp:8000
        ```
     4. Jalankan Flutter:
        ```bash
        cd mobile
        flutter run --dart-define=API_BASE_URL=http://localhost:8000/api/v1
        ```
   - **HP Android Fisik via Wi-Fi (1 jaringan yang sama dengan PC):**
     ```bash
     cd mobile
     flutter run --dart-define=API_BASE_URL=http://192.168.1.10:8000/api/v1
     ```
     *(Ganti `192.168.1.10` dengan IP lokal PC dari `ipconfig` / `ifconfig`.)*
   - **Web (Chrome):**
     ```bash
     cd mobile
     flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8000/api/v1
     ```
     *(Di Web/Desktop, fitur push FCM otomatis nonaktif secara aman dan aplikasi memakai fallback polling 5–10 detik.)*

### Mode 2 — Terhubung ke Mock API Server Lokal (`mock-api/`)

Cocok untuk uji cepat tanpa MySQL/Laravel:

1. Jalankan server Mock API di terminal terpisah (dari root repo):
   ```bash
   php -S 0.0.0.0:4010 mock-api/server.php
   ```
2. Jalankan Flutter:
   - **Android Emulator:**
     ```bash
     cd mobile
     flutter run --dart-define=API_BASE_URL=http://10.0.2.2:4010/api/v1
     ```
   - **Chrome / Desktop (menggunakan default `http://localhost:4010/api/v1`):**
     ```bash
     cd mobile
     flutter run -d chrome
     ```

### Mode 3 — Offline *In-App Mock* (Tanpa Server Sama Sekali)

Menjalankan seluruh alur aplikasi (login, katalog, keranjang, checkout, tiket, pengaturan akun, OTP reset, dan simulasi `/device-tokens`) secara lokal di memori aplikasi:

```bash
cd mobile
flutter run --dart-define=USE_MOCK_API=true
```

> **Tip:** Di layar Login juga tersedia tombol cepat **`Isi Akun Uji (customer1@kopikita.test)`** serta indikator/toggle **`Mode Server API` / `Mode Mock In-App`**.

---

## Akun Uji Bawaan

| Email | Kata Sandi | Peran | Keterangan |
| :--- | :--- | :--- | :--- |
| `customer1@kopikita.test` | `password` | `customer` | Akun pelanggan utama (`081234567890`). |
| `barista.sudirman@kopikita.test` | `password` | `barista` | Barista `OUT-01` Sudirman Plaza — ditolak di mobile (khusus Dashboard Web). |
| `barista.kuningan@kopikita.test` | `password` | `barista` | Barista `OUT-02` Kuningan Tower — ditolak di mobile (khusus Dashboard Web). |
| `admin@kopikita.test` | `password` | `admin` | Admin lintas outlet — ditolak di mobile (khusus Dashboard Web). |

---

## Setup Firebase Cloud Messaging (Mobile & Backend)

Aplikasi tetap dapat di-build dan dijalankan tanpa konfigurasi Firebase — fitur push otomatis nonaktif secara aman dan polling status pesanan 5–10 detik tetap berjalan normal.

Untuk mengaktifkan **push notification FCM nyata**, tim pengembang membutuhkan **dua file konfigurasi lokal dari proyek Firebase yang sama** (keduanya sudah diabaikan oleh `.gitignore` dan **tidak boleh** di-commit ke Git): satu untuk aplikasi Android (`mobile/`) dan satu file kredensial *service account* JSON untuk server Laravel (`backend/`).

### 1. Konfigurasi Sisi Mobile (`mobile/`)

1. Siapkan file konfigurasi Firebase Android untuk package **`com.kopikita.mobile`** (diperoleh dari pengelola proyek atau dari [Firebase Console](https://console.firebase.google.com/)), lalu simpan secara lokal di:
   ```text
   mobile/android/app/google-services.json
   ```
   File ini sudah diabaikan oleh `mobile/.gitignore`.
2. Plugin Gradle `com.google.gms.google-services` di `mobile/android/app/build.gradle.kts` akan aktif otomatis saat file tersebut terdeteksi.
3. **Wajib Full Stop & Rebuild APK:** Jika sebelumnya `flutter run` sudah berjalan tanpa file tersebut, **hot reload (`r`) atau hot restart (`R`) tidak cukup**. Hentikan total proses Flutter (`q` atau `Ctrl+C`), lalu jalankan ulang penuh:
   ```bash
   cd mobile
   flutter run --dart-define=API_BASE_URL=http://localhost:8000/api/v1
   ```
   *(Proses Gradle akan menghasilkan resource Firebase di `mobile/build/app/generated/res/google-services` dan memasang APK baru ke perangkat.)*

### 2. Konfigurasi Sisi Backend (`backend/`)

1. Simpan file kredensial *service account* Firebase (format `.json`) di dalam direktori lokal:
   ```text
   backend/storage/app/
   ```
   Direktori ini sudah diabaikan oleh `backend/storage/app/.gitignore`.
2. Tambahkan / perbarui konfigurasi berikut pada `backend/.env`:
   ```env
   QUEUE_CONNECTION=database

   FCM_ENABLED=true
   FCM_PROJECT_ID=<project-id-firebase>
   FCM_CREDENTIALS_PATH=<path-absolut-repo>/backend/storage/app/<nama-file-kredensial>.json
   FCM_BASE_URL=https://fcm.googleapis.com
   ```
   - Isi `FCM_PROJECT_ID` sesuai nilai field `project_id` yang tertera di dalam file kredensial JSON.
   - Pastikan nama file pada `FCM_CREDENTIALS_PATH` **persis sama** dengan nama file yang disimpan di `backend/storage/app/` (di Windows disarankan memakai garis miring `/`).
3. **Khusus Pengguna PHP Windows (Scoop / ZIP manual) — Cegah `cURL error 60`:**
   Jika PHP di Windows belum memiliki sertifikat CA, pengiriman request ke Google OAuth (`https://oauth2.googleapis.com/token`) akan gagal dengan `cURL error 60: unable to get local issuer certificate`. Cara mengatasi:
   - Cek lokasi `php.ini` aktif dengan menjalankan `php --ini` (lihat baris `Loaded Configuration File`).
   - Buka `php.ini`, aktifkan dan arahkan `curl.cainfo` serta `openssl.cafile` ke bundle CA certificate yang valid (misalnya bawaan Git for Windows di `<folder-git>\mingw64\etc\ssl\certs\ca-bundle.crt` atau `<folder-git>\ucrt64\etc\ssl\certs\ca-bundle.crt`, atau `cacert.pem` dari `https://curl.se/docs/caextract.html`):
     ```ini
     curl.cainfo = "<path-absolut-ke-ca-bundle.crt-atau-cacert.pem>"
     openssl.cafile = "<path-absolut-ke-ca-bundle.crt-atau-cacert.pem>"
     ```
4. **Restart kedua terminal backend** setelah mengubah `backend/.env` atau `php.ini`:
   ```bash
   # Terminal 1
   cd backend
   php artisan serve --host=0.0.0.0 --port=8000

   # Terminal 2
   cd backend
   php artisan queue:work
   ```

### 3. Pengujian End-to-End Notifikasi Pesanan (Tim Frontend & Backend)

Pastikan kelima komponen berikut sudah aktif bersamaan: MySQL (migrasi terbaru selesai), `php artisan serve --host=0.0.0.0 --port=8000`, `php artisan queue:work`, Dashboard Web (`web/` → `npm run dev`), dan aplikasi Mobile (`flutter run` hasil full rebuild).

1. **Login & Registrasi Token di Mobile:**
   - Login sebagai `customer1@kopikita.test` (kata sandi `password`) pada HP/Emulator Android dengan Google Play Services.
   - Setujui dialog izin notifikasi OS (`POST_NOTIFICATIONS` pada Android 13+); aplikasi otomatis mengirim token ke `POST /api/v1/device-tokens`.
   - *(Cek Backend)* Pastikan tabel `user_device_tokens` di MySQL sudah memiliki baris baru untuk `user_id` pelanggan tersebut.
2. **Buat Pesanan dari Mobile:**
   - Pilih outlet (mis. `OUT-01` Sudirman Plaza — perhatikan jam operasional `07.00–17.00 WIB` sesuai `BR-07`), tambahkan menu ke keranjang, lalu lakukan checkout.
3. **Picu Transisi Status dari Dashboard Web Barista (`web/`):**
   - Login di Dashboard Web sebagai `barista.sudirman@kopikita.test` (kata sandi `password`).
   - Sesuai aturan bisnis **`BR-10`**, push notification hanya dikirim oleh backend pada **2 transisi oleh staf**:
     - **Skenario `ORDER_READY`:** Ubah status `MENUNGGU` → `DIPROSES` *(tidak mengirim push)* → **`SIAP_DIAMBIL`** *(memicu push `"Pesanan <KODE> Siap Diambil!"`)*.
     - **Skenario `ORDER_CANCELLED`:** Buat pesanan baru lagi, lalu dari Web Barista ubah langsung `MENUNGGU` → **`DIBATALKAN`** dengan alasan pembatalan *(memicu push `"Pesanan <KODE> Dibatalkan"`)*.
   - *(Transisi `MENUNGGU → DIPROSES`, `SIAP_DIAMBIL → SELESAI`, serta pembatalan oleh pelanggan sendiri memang tidak memicu push notification.)*
4. **Verifikasi Hasil di Mobile & Backend:**
   - **Backend Queue:** Terminal `php artisan queue:work` memproses `App\Jobs\SendOrderStatusPush` dengan status `DONE` dan tabel `failed_jobs` kosong.
   - **Foreground (aplikasi terbuka):** Heads-up banner muncul pada channel `kopikita_orders` (`Status Pesanan`) dan status pesanan di aplikasi langsung terbarui tanpa menunggu interval polling.
   - **Background (aplikasi di-minimize):** Notifikasi muncul di panel notifikasi OS; mengetuknya langsung membuka `OrderTicketScreen` untuk `order_id` terkait (tanpa menumpuk layar duplikat jika tiket yang sama sudah terbuka).
   - **Terminated (aplikasi ditutup total):** Notifikasi tetap diterima OS; mengetuknya meluncurkan aplikasi dan langsung membuka `OrderTicketScreen` untuk pesanan tersebut.
   - **Logout:** Token perangkat dilepas otomatis melalui `DELETE /api/v1/device-tokens` sebelum token Sanctum dicabut (baris pada tabel `user_device_tokens` ikut terhapus).

> **Catatan iOS:** Dukungan APNs iOS dijadwalkan pasca-MVP.

---

## Analisis, Pengujian, & Build APK

Jalankan seluruh perintah berikut dari direktori `mobile/`:

```bash
# Analisis statis (lint & type check)
flutter analyze

# Jalankan seluruh unit & widget tests
flutter test

# Jalankan khusus suite push notification (MOB-07)
flutter test test/push_notification_test.dart

# Build Android Debug APK (berjalan baik dengan maupun tanpa konfigurasi Firebase)
flutter build apk --debug

# Build Android Release APK (dengan API_BASE_URL produksi/staging)
flutter build apk --release --dart-define=API_BASE_URL=https://api.kopikita.example/api/v1
```

Hasil build APK tersimpan di `mobile/build/app/outputs/flutter-apk/`.

---

## Troubleshooting

- **`adb.exe: device unauthorized` / `$ADB_VENDOR_KEYS is not set` saat menjalankan `adb reverse`:**
  HP Android belum memberikan izin USB Debugging untuk PC ini (Anda **tidak** perlu mengatur `$ADB_VENDOR_KEYS`).
  1. Buka kunci layar HP dan setujui pop-up **"Allow USB debugging?"** (centang *Always allow from this computer*).
  2. Jika pop-up tidak muncul: masuk **Pengaturan → Developer Options → Revoke USB debugging authorizations**, matikan lalu nyalakan lagi **USB Debugging**, cabut-colok kabel USB (ubah mode USB ke **File Transfer / MTP**), lalu jalankan:
     ```bash
     adb kill-server
     adb start-server
     adb devices
     ```
  3. Lanjutkan `adb reverse tcp:8000 tcp:8000` setelah status perangkat berubah menjadi **`device`**.
- **Muncul HTTP 500 saat login (`Unknown column 'users.deleted_at'` di `laravel.log`):**
  Database MySQL lokal masih tertinggal dari migrasi terbaru. Jalankan `cd backend && php artisan migrate` (atau `php artisan migrate:fresh --seed` untuk reset data) lalu coba login ulang.
- **Aplikasi tidak bisa terhubung ke `localhost:8000`:**
  - Di **Android Emulator**, gunakan `http://10.0.2.2:8000/api/v1` (atau jalankan `adb reverse tcp:8000 tcp:8000`).
  - Di **HP Android Fisik via USB**, pastikan `php artisan serve --host=0.0.0.0 --port=8000` aktif dan jalankan ulang `adb reverse tcp:8000 tcp:8000` (perintah ini terhapus setiap kali kabel dicabut-colok).
- **Notifikasi FCM tidak muncul padahal konfigurasi Firebase sudah dipasang:**
  Periksa secara berurutan:
  1. **Belum full rebuild APK:** Pastikan `flutter run` yang lama sudah dihentikan total (`q`/`Ctrl+C`) lalu dijalankan ulang agar Gradle mem-build APK baru dengan konfigurasi Firebase. Jika di `backend/storage/logs/laravel.log` muncul `Push FCM dilewati: pelanggan tanpa device token` atau tabel `user_device_tokens` masih kosong, artinya APK di HP masih versi lama atau izin notifikasi belum diberikan.
  2. **Backend `.env` belum aktif atau path kredensial salah:** Pastikan `FCM_ENABLED=true`, `FCM_PROJECT_ID` sesuai, dan nama file di `FCM_CREDENTIALS_PATH` persis sama dengan file JSON di `backend/storage/app/`.
  3. **Lupa restart proses backend:** Restart `php artisan serve` dan `php artisan queue:work` setiap kali mengubah `backend/.env` atau `php.ini`.
  4. **Error SSL di PHP Windows (`cURL error 60`):** Periksa tabel `failed_jobs` atau `backend/storage/logs/laravel.log`; jika muncul `unable to get local issuer certificate`, atur `curl.cainfo` dan `openssl.cafile` di `php.ini` (lihat bagian Setup FCM Backend langkah 3), lalu restart kedua terminal backend.
  5. **Menguji transisi status yang tidak memicu push:** Pastikan menguji transisi `DIPROSES → SIAP_DIAMBIL` atau `MENUNGGU → DIBATALKAN` oleh barista (`BR-10`).
  6. **Emulator tanpa Google Play:** Pastikan AVD emulator menggunakan system image **Google Play** (bukan AOSP polos).
- **Izin notifikasi telanjur ditolak:**
  Aktifkan kembali izin notifikasi aplikasi **KopiKita** di Pengaturan OS Android lalu kembali ke aplikasi — token FCM akan otomatis tersinkron saat aplikasi kembali ke foreground (`resumed`).
