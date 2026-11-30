# KopiKita Mobile (Flutter)

Aplikasi pelanggan pre-order KopiKita berbasis Flutter (`com.kopikita.mobile`).

## Menjalankan Aplikasi

```bash
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
```

Untuk mode offline *in-app mock* tanpa backend:

```bash
flutter run --dart-define=USE_MOCK_API=true
```

## Setup Firebase Cloud Messaging (Android)

Aplikasi tetap dapat di-build dan dijalankan tanpa konfigurasi Firebase (fitur push akan nonaktif dengan aman dan polling status pesanan 5–10 detik tetap aktif). Untuk mengaktifkan push notification FCM nyata di Android:

1. Buka [Firebase Console](https://console.firebase.google.com/) dan pilih proyek Firebase yang sama dengan kredensial service account backend (`API-12`).
2. Tambahkan aplikasi Android baru dengan **Android package name**: `com.kopikita.mobile`.
3. Unduh file `google-services.json` lalu simpan secara lokal di:
   ```text
   mobile/android/app/google-services.json
   ```
   File ini sudah diabaikan oleh `mobile/.gitignore` dan tidak boleh di-commit ke Git.
4. Plugin Gradle `com.google.gms.google-services` di `mobile/android/app/build.gradle.kts` aktif otomatis saat file `google-services.json` terdeteksi.
5. Pastikan backend `API-12` berjalan dengan `FCM_ENABLED=true`, kredensial service account terpasang, serta queue worker aktif (`php artisan queue:work`).

### Pengujian End-to-End Notifikasi Pesanan

1. Jalankan aplikasi pada emulator/perangkat Android (dengan Google Play Services) dan login sebagai akun `customer`.
2. Setujui dialog izin notifikasi OS (`POST_NOTIFICATIONS` pada Android 13+); aplikasi otomatis memanggil `POST /api/v1/device-tokens`.
3. Buat pesanan pre-order, lalu dari Dashboard Web Barista ubah status pesanan menjadi `SIAP_DIAMBIL` (`ORDER_READY`) atau batalkan pesanan (`DIBATALKAN` / `ORDER_CANCELLED`).
4. Verifikasi:
   - **Foreground:** Heads-up banner tampil pada channel `kopikita_orders` (`Status Pesanan`) dan status di aplikasi langsung terbarui.
   - **Background / Terminated:** Mengetuk notifikasi langsung membuka `OrderTicketScreen` untuk `order_id` terkait.
   - **Logout:** Token perangkat dilepas otomatis melalui `DELETE /api/v1/device-tokens` sebelum sesi Sanctum dicabut.

> **Catatan iOS:** Dukungan APNs iOS dijadwalkan pasca-MVP.
