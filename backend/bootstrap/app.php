<?php

use App\Domain\DomainRuleException;
use Illuminate\Database\QueryException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__ . '/../routes/web.php',
        api: __DIR__ . '/../routes/api.php',
        commands: __DIR__ . '/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->redirectGuestsTo('/');
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(fn (Request $request) => $request->is('api/*') || $request->expectsJson());

        // Business rule broken -> 422 with a human-readable message.
        $exceptions->render(function (DomainRuleException $e, Request $request) {
            return response()->json(['message' => $e->getMessage()], 422);
        });

        // The database trigger blocked a change to an approved entry.
        $exceptions->render(function (QueryException $e, Request $request) {
            if (str_contains($e->getMessage(), 'Approved gold transactions')) {
                return response()->json(['message' => 'Approved transactions are locked. Request an amendment instead.'], 422);
            }

            return null;
        });
    })->create();
