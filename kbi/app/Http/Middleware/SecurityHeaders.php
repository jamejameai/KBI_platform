<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;

class SecurityHeaders
{
    public function handle(Request $request, Closure $next)
    {
        $response = $next($request);
        $h = $response->headers;
        $h->set('X-Content-Type-Options', 'nosniff');
        if ($request->is('tg/*') || $request->is('o/*')) {
            $h->remove('X-Frame-Options');
            $h->set('Content-Security-Policy', "frame-ancestors 'self' https://web.telegram.org https://*.telegram.org");
        } else {
            $h->set('X-Frame-Options', 'SAMEORIGIN');
        }
        $h->set('Referrer-Policy', 'strict-origin-when-cross-origin');
        $h->set('Permissions-Policy', 'camera=(self), microphone=(), geolocation=()');
        if ($request->isSecure()) {
            $h->set('Strict-Transport-Security', 'max-age=31536000; includeSubDomains');
        }

        return $response;
    }
}
