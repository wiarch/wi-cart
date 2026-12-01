<?php

use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        // Apache Alias /api → public strips /api from the path (Laravel sees
        // /auth/google). Leave empty on VPS. Local `artisan serve`: API_PREFIX=api
        apiPrefix: env('API_PREFIX', ''),
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware) {
        // Token auth only (Flutter web/mobile). Do NOT enable statefulApi():
        // same-origin browser calls would require CSRF and return 419.
        $middleware->api(prepend: [
            \App\Http\Middleware\ForceJsonResponse::class,
        ]);
    })
    ->withExceptions(function (Exceptions $exceptions) {
        //
    })->create();
