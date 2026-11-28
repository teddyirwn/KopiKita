<?php

namespace App\Providers;

use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;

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
    }
}
