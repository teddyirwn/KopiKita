<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\V1\Auth\ForgotPasswordRequest;
use App\Http\Requests\Api\V1\Auth\ResetPasswordRequest;
use App\Mail\ResetPasswordOtpMail;
use App\Models\PasswordResetOtp;
use App\Models\User;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;

class PasswordResetController extends Controller
{
    use ApiResponse;

    private const OTP_TTL_MINUTES = 10;

    private const OTP_MAX_ATTEMPTS = 5;

    public function forgot(ForgotPasswordRequest $request): JsonResponse
    {
        $email = $request->validated('email');
        $user = User::where('email', $email)->first();

        // Anti-enumerasi: OTP hanya dibuat & dikirim untuk akun terdaftar yang aktif.
        if ($user !== null && $user->is_active) {
            $otp = (string) random_int(100000, 999999);

            PasswordResetOtp::updateOrCreate(
                ['email' => $email],
                [
                    'otp_hash' => Hash::make($otp),
                    'attempts' => 0,
                    'expires_at' => now()->addMinutes(self::OTP_TTL_MINUTES),
                    'last_sent_at' => now(),
                ]
            );

            Mail::to($user->email)->queue(new ResetPasswordOtpMail($user, $otp));
        }

        return $this->successResponse([
            'expires_in' => self::OTP_TTL_MINUTES * 60,
            'resend_after' => 60,
        ], 'Jika email terdaftar, kode OTP telah dikirim.');
    }

    public function reset(ResetPasswordRequest $request): JsonResponse
    {
        $email = $request->validated('email');
        $otp = $request->validated('otp');

        // Validasi format (FormRequest) berjalan lebih dulu sehingga tidak memakan percobaan OTP.
        $record = PasswordResetOtp::find($email);

        if ($record === null) {
            return $this->errorResponse(
                'OTP_INVALID',
                'Kode OTP salah, atau tidak ada OTP aktif untuk email tersebut.',
                422
            );
        }

        if ($record->attempts >= self::OTP_MAX_ATTEMPTS) {
            $record->delete();

            return $this->errorResponse(
                'OTP_ATTEMPTS_EXCEEDED',
                'Kode OTP salah 5 kali. Minta kode baru.',
                422
            );
        }

        if ($record->expires_at->isPast()) {
            $record->delete();

            return $this->errorResponse(
                'OTP_EXPIRED',
                'Kode OTP sudah kedaluwarsa. Minta kode baru.',
                422
            );
        }

        if (! Hash::check($otp, $record->otp_hash)) {
            $record->increment('attempts');
            $record->refresh();

            if ($record->attempts >= self::OTP_MAX_ATTEMPTS) {
                $record->delete();

                return $this->errorResponse(
                    'OTP_ATTEMPTS_EXCEEDED',
                    'Kode OTP salah 5 kali. Minta kode baru.',
                    422
                );
            }

            return $this->errorResponse(
                'OTP_INVALID',
                'Kode OTP salah.',
                422,
                ['remaining_attempts' => self::OTP_MAX_ATTEMPTS - $record->attempts]
            );
        }

        $user = User::where('email', $email)->first();

        if ($user === null) {
            $record->delete();

            return $this->errorResponse(
                'OTP_INVALID',
                'Kode OTP salah, atau tidak ada OTP aktif untuk email tersebut.',
                422
            );
        }

        DB::transaction(function () use ($user, $record, $request): void {
            $user->update(['password' => $request->validated('password')]);
            $user->tokens()->delete();
            DB::table('user_device_tokens')->where('user_id', $user->id)->delete();
            $record->delete();
        });

        return $this->successResponse(null, 'Password berhasil direset. Silakan login ulang.');
    }
}
