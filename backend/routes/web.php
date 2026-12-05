<?php

use Illuminate\Support\Facades\Route;
use Illuminate\Support\Str;

/*
|--------------------------------------------------------------------------
| Rotas web
|--------------------------------------------------------------------------
| O EcoMap não tem telas web. A única exceção é /map-embed: uma página
| estática que só exibe o mapa (Maps JavaScript API) para o WebView2 do app
| no Windows. Ela não acessa dados do sistema; os marcadores chegam do app
| por mensagem.
*/

Route::get('/map-embed', function () {
    $nonce = Str::random(32);
    $key = config('ecomap.google.js_key');

    $csp = implode('; ', [
        "default-src 'none'",
        "script-src 'nonce-{$nonce}' https://maps.googleapis.com https://maps.gstatic.com",
        "style-src 'unsafe-inline' https://fonts.googleapis.com",
        'font-src https://fonts.gstatic.com',
        'img-src data: https://*.googleapis.com https://*.gstatic.com https://*.google.com https://*.ggpht.com',
        'connect-src https://*.googleapis.com https://*.google.com https://*.gstatic.com',
        'worker-src blob:',
        "base-uri 'none'",
        "form-action 'none'",
        "frame-ancestors 'none'",
    ]);

    return response()
        ->view('map-embed', ['nonce' => $nonce, 'key' => $key])
        ->header('Content-Security-Policy', $csp)
        ->header('Cache-Control', 'no-store');
})->name('map-embed');
