<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <title>Kode OTP Reset Password KopiKita</title>
</head>
<body style="font-family: sans-serif; color: #171412;">
    <h1>Reset Password KopiKita</h1>
    <p>Halo {{ $user->name }},</p>
    <p>Kami menerima permintaan reset password untuk akun KopiKita Anda. Gunakan kode OTP berikut:</p>
    <p style="font-size: 28px; font-weight: bold; letter-spacing: 6px;">{{ $otp }}</p>
    <p>Kode ini berlaku selama 10 menit dan hanya dapat digunakan sekali. Jika Anda tidak meminta reset password, abaikan email ini.</p>
    <p>Terima kasih,<br>Tim KopiKita</p>
</body>
</html>
