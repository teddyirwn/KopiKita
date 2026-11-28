<?php

namespace App\Providers;

use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Illuminate\Support\Str;

class AppServiceProvider extends ServiceProvider
{
    /**
     * Register any application services.
     */
    public function register(): void
    {
        //
    }

    /**
     * Bootstrap any application services.
     */
    public function boot(): void
    {
        RateLimiter::for('profile-password', function ($job) {
            return Limit::perMinute(5)->by(optional($job->user())->id ?: $job->ip());
        });

        RateLimiter::for('profile-photo', function ($job) {
            return Limit::perMinute(10)->by(optional($job->user())->id ?: $job->ip());
        });

        RateLimiter::for('forgot-password', function (Request $request) {
            $email = Str::lower((string) $request->input('email'));

            return [
                Limit::perMinute(5)->by('ip:'.$request->ip()),
                Limit::perMinute(1)->by('email-min:'.$email),
                Limit::perHour(5)->by('email-hour:'.$email),
            ];
        });

        RateLimiter::for('reset-password', function (Request $request) {
            $email = Str::lower((string) $request->input('email'));

            return Limit::perMinute(5)->by('reset:'.$request->ip().':'.$email);
        });
    }
}
