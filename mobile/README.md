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
- **Android SDK / Emulator:** Disarankan image emulator **Google Play** (Android 13 / API 33+ untuk menguji prompt izin `POST_NOTIFICATIONS` dan FCM nyata)
- **Opsional:** Chrome (untuk menjalankan target Web) atau Windows Desktop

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

1. Jalankan server Backend Laravel di terminal terpisah:
   ```bash
   cd backend
   php artisan serve --host=0.0.0.0 --port=8000
   ```
   Jika ingin menguji pengiriman push notification FCM (`API-12`), jalankan juga queue worker di terminal lain:
   ```bash
   cd backend
   php artisan queue:work
   ```

2. Jalankan aplikasi mobile sesuai perangkat target:
   - **Android Emulator:**
     ```bash
     cd mobile
     flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
     ```
   - **HP Android Fisik via Kabel USB (paling praktis & stabil):**
     ```bash
     adb reverse tcp:8000 tcp:8000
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
| `barista.sudirman@kopikita.test` | `password` | `barista` | Ditolak di aplikasi mobile (khusus Dashboard Web). |
| `admin@kopikita.test` | `password` | `admin` | Ditolak di aplikasi mobile (khusus Dashboard Web). |

---

## Setup Firebase Cloud Messaging (Android)

Aplikasi tetap dapat di-build dan dijalankan tanpa konfigurasi Firebase — fitur push otomatis nonaktif secara aman dan polling status pesanan 5–10 detik tetap berjalan normal. Untuk mengaktifkan push notification FCM nyata di Android:

1. Buka [Firebase Console](https://console.firebase.google.com/) dan pilih proyek Firebase yang sama dengan kredensial service account backend (`API-12`).
2. Tambahkan aplikasi Android baru dengan **Android package name**: `com.kopikita.mobile`.
3. Unduh file `google-services.json`, lalu simpan secara lokal di:
   ```text
   mobile/android/app/google-services.json
   ```
   File ini sudah diabaikan oleh `mobile/.gitignore` dan **tidak boleh** di-commit ke Git.
4. Plugin Gradle `com.google.gms.google-services` di `mobile/android/app/build.gradle.kts` akan aktif otomatis saat `google-services.json` terdeteksi.
5. Pastikan `.env` pada `backend/` sudah mengaktifkan FCM dan queue worker berjalan:
   ```env
   FCM_ENABLED=true
   FCM_PROJECT_ID=<project-id-firebase>
   FCM_CREDENTIALS_PATH=<path-absolut-service-account.json>
   ```
   Lalu jalankan:
   ```bash
   cd backend
   php artisan queue:work
   ```

### Pengujian End-to-End Notifikasi Pesanan

1. Jalankan aplikasi pada emulator/HP Android (dengan Google Play Services) yang terhubung ke Backend Laravel (`Mode 1`), lalu login sebagai `customer1@kopikita.test`.
2. Setujui dialog izin notifikasi OS (`POST_NOTIFICATIONS` pada Android 13+); aplikasi otomatis mengirim token ke `POST /api/v1/device-tokens`.
3. Buat pesanan pre-order di aplikasi mobile.
4. Dari Dashboard Web Barista (`web/`), ubah status pesanan menjadi **`SIAP_DIAMBIL`** (`ORDER_READY`) atau batalkan pesanan (**`DIBATALKAN`** / `ORDER_CANCELLED`).
5. Verifikasi hasil:
   - **Foreground:** Heads-up banner muncul pada channel `kopikita_orders` (`Status Pesanan`) dan status pesanan di aplikasi langsung terbarui tanpa menunggu interval polling.
   - **Background / Terminated:** Mengetuk notifikasi langsung membuka `OrderTicketScreen` untuk `order_id` terkait (tanpa menumpuk layar duplikat jika tiket yang sama sudah terbuka).
   - **Logout:** Token perangkat dilepas otomatis melalui `DELETE /api/v1/device-tokens` sebelum token Sanctum dicabut.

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

# Build Android Debug APK (berjalan baik dengan maupun tanpa google-services.json)
flutter build apk --debug

# Build Android Release APK (dengan API_BASE_URL produksi/staging)
flutter build apk --release --dart-define=API_BASE_URL=https://api.kopikita.example/api/v1
```

Hasil build APK tersimpan di `mobile/build/app/outputs/flutter-apk/`.

---

## Troubleshooting Singkat

- **Aplikasi di Android Emulator tidak bisa terhubung ke `localhost:8000`:** Gunakan `http://10.0.2.2:8000/api/v1` (atau jalankan `adb reverse tcp:8000 tcp:8000` jika ingin tetap memakai `localhost`).
- **Notifikasi FCM tidak diterima di Emulator Android:** Pastikan AVD emulator menggunakan system image **Google Play** (bukan AOSP polos), `google-services.json` sudah ada di `mobile/android/app/`, `FCM_ENABLED=true` di `backend/.env`, dan `php artisan queue:work` sedang berjalan.
- **Izin notifikasi telanjur ditolak:** Aktifkan kembali izin notifikasi aplikasi **KopiKita** di Pengaturan OS Android lalu kembali ke aplikasi — token FCM akan otomatis tersinkron saat aplikasi kembali ke foreground (`resumed`).
