<?php

/*
|--------------------------------------------------------------------------
| Configurações próprias do EcoMap
|--------------------------------------------------------------------------
|
| Valores técnicos que não mudam pelo app. Parâmetros de negócio ajustáveis
| pelos administradores (limites, raio, retenção, textos legais) ficam na
| tabela app_settings (ver App\Services\SettingsService).
|
*/

return [

    // Fuso horário de exibição. O banco e a aplicação trabalham em UTC.
    'display_timezone' => 'America/Sao_Paulo',

    // Chave do HMAC-SHA256 do CPF (nunca reutilizar o APP_KEY).
    'cpf_hash_key' => env('CPF_HASH_KEY'),

    'super_admin' => [
        'name' => env('ECOMAP_SUPER_ADMIN_NAME', 'Super administrador'),
        'email' => env('ECOMAP_SUPER_ADMIN_EMAIL'),
        'password' => env('ECOMAP_SUPER_ADMIN_PASSWORD'),
    ],

    'demo' => [
        'center_lat' => env('DEMO_MAP_CENTER_LAT'),
        'center_lng' => env('DEMO_MAP_CENTER_LNG'),
    ],

    'tokens' => [
        // Cidadãos: 30 dias.
        'citizen_ttl_minutes' => 60 * 24 * 30,
        // Administradores: 8 horas, inválido após 30 minutos sem uso.
        'admin_ttl_minutes' => 60 * 8,
        'admin_idle_minutes' => 30,
    ],

    /*
    | Proxies reversos confiáveis (Nginx, balanceador de carga), separados por
    | vírgula: IPs ou faixas CIDR. Só deles a API aceita X-Forwarded-For/Proto.
    | Vazio = nenhum (API exposta direto). Nunca use * com a API exposta direto.
    */
    'trusted_proxies' => env('TRUSTED_PROXIES'),

    'mail' => [
        // Nome do remetente dos e-mails do app.
        'from_name' => env('ECOMAP_MAIL_FROM_NAME') ?: 'Suporte EcoTech · EcoMap',
    ],

    'auth' => [
        // Desafio do login em duas etapas (uso único).
        'challenge_ttl_minutes' => 5,
        // Bloqueio de qualquer conta após tentativas erradas (senha ou código), em qualquer IP.
        'lockout_attempts' => 5,
        'lockout_minutes' => 5,
        // Limite de login por identificador + IP, com bloqueio progressivo.
        'login_attempts_per_minute' => 5,
        // Confirmação de senha válida para ações sensíveis.
        'password_confirmation_minutes' => 10,
    ],

    'codes' => [
        'ttl_minutes' => 15,
        'max_attempts' => 5,
        'resend_per_minute' => 1,
        'resend_per_hour' => 5,
    ],

    'two_factor' => [
        'issuer' => env('APP_NAME', 'EcoMap'),
        'recovery_codes' => 8,
    ],

    'points' => [
        // Raio da detecção de duplicidade na tela de aprovação (lista "Pontos próximos").
        'duplicate_radius_m' => 200,
        // Raio do selo "Possível duplicado" na lista de pendentes.
        'duplicate_badge_radius_m' => 100,
        // Raio máximo aceito na busca por posição.
        'max_search_radius_m' => 50000,
    ],

    'pagination' => [
        'default' => 20,
        'max' => 100,
    ],

    'uploads' => [
        'max_kilobytes' => 4096,
        'max_dimension_px' => 1920,
    ],

    'google' => [
        'server_key' => env('GOOGLE_MAPS_SERVER_KEY'),
        'js_key' => env('GOOGLE_MAPS_JS_KEY'),
        'timeout_seconds' => 8,
        'routes_daily_limit' => (int) (env('GOOGLE_ROUTES_DAILY_LIMIT') ?: 300),
    ],

    // Endereços (preencher o endereço pelo mapa e "Buscar endereço").
    // auto: Google se houver GOOGLE_MAPS_SERVER_KEY, senão OpenStreetMap.
    'geocoding' => [
        'provider' => env('GEOCODING_PROVIDER') ?: 'auto', // auto | google | osm | off
        'nominatim_url' => rtrim(env('NOMINATIM_URL') ?: 'https://nominatim.openstreetmap.org', '/'),
        'photon_url' => rtrim(env('PHOTON_URL') ?: 'https://photon.komoot.io', '/'),
        // Os servidores públicos do OSM exigem identificar o app.
        'user_agent' => env('GEOCODING_USER_AGENT') ?: 'EcoMap/1.0 (+https://github.com/EEEP-Amelia-Figueiredo-de-Lavor/EcoMap)',
        'timeout_seconds' => 8,
    ],

];
