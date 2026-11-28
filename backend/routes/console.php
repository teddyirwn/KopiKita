<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Schedule::call(fn () => DB::table('password_reset_otps')
    ->where('expires_at', '<', now())
    ->delete())
    ->daily()
    ->description('Bersihkan OTP reset password yang kedaluwarsa');
