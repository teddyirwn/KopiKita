<?php

namespace App\Http\Middleware;

use App\Traits\ApiResponse;
use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

class EnsureOutletAccess
{
    use ApiResponse;

    public function handle(Request $request, Closure $next): Response
    {
        $user = $request->user();
        $routeOutletId = $request->route('outletId');

        if ($user && $user->role === 'barista' && $routeOutletId !== null) {
            if ((int) $user->outlet_id !== (int) $routeOutletId) {
                return $this->errorResponse(
                    'OUTLET_MISMATCH',
                    'Barista hanya dapat mengakses data milik outlet penugasannya.',
                    403
                );
            }
        }

        return $next($request);
    }
}