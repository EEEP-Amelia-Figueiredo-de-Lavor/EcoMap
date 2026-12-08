<?php

namespace App\Providers;

use App\Models\CollectionPoint;
use App\Models\PersonalAccessToken;
use App\Models\User;
use App\Policies\CollectionPointPolicy;
use App\Policies\PersonalAccessTokenPolicy;
use App\Support\PermissionCatalog;
use Illuminate\Cache\RateLimiting\Limit;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Gate;
use Illuminate\Support\Facades\RateLimiter;
use Illuminate\Support\ServiceProvider;
use Laravel\Sanctum\Sanctum;

class AppServiceProvider extends ServiceProvider
{
    public function register(): void {}

    public function boot(): void
    {
        Sanctum::usePersonalAccessTokenModel(PersonalAccessToken::class);

        // Sessão curta de administrador: token inválido após 30 minutos sem uso.
        // Roda antes de o Sanctum atualizar last_used_at.
        Sanctum::authenticateAccessTokensUsing(function (PersonalAccessToken $token, bool $isValid) {
            if (! $isValid) {
                return false;
            }
            $user = $token->tokenable;
            if ($user instanceof User && $user->isAdmin() && $token->last_used_at
                && $token->last_used_at->lt(now()->subMinutes(config('ecomap.tokens.admin_idle_minutes')))) {
                $token->delete();

                return false;
            }

            return true;
        });

        Gate::policy(CollectionPoint::class, CollectionPointPolicy::class);
        Gate::policy(PersonalAccessToken::class, PersonalAccessTokenPolicy::class);

        // Permissões granulares: Gate::allows('collection_points.review') consulta o perfil do usuário.
        $slugs = array_flip(PermissionCatalog::slugs());
        Gate::before(function (User $user, string $ability) use ($slugs) {
            return isset($slugs[$ability]) ? $user->hasPermission($ability) : null;
        });

        // Lista de perfis: quem dá perfis (admins.manage) ou edita perfis (roles.manage).
        Gate::define('roles.view', fn (User $user) => $user->hasPermission('admins.manage') || $user->hasPermission('roles.manage'));

        $this->configureRateLimiting();
    }

    private function configureRateLimiting(): void
    {
        $byUserOrIp = fn (Request $request) => $request->user()?->id ? 'u:'.$request->user()->id : 'ip:'.$request->ip();

        RateLimiter::for('api', fn (Request $request) => Limit::perMinute(120)->by($byUserOrIp($request)));
        RateLimiter::for('auth', fn (Request $request) => Limit::perMinute(20)->by($request->ip()));
        RateLimiter::for('register', fn (Request $request) => [
            Limit::perMinute(3)->by($request->ip()),
            Limit::perHour(10)->by($request->ip()),
        ]);
        RateLimiter::for('codes', fn (Request $request) => Limit::perMinute(10)->by($byUserOrIp($request)));
        RateLimiter::for('suggestions', fn (Request $request) => Limit::perHour(20)->by($byUserOrIp($request)));
        RateLimiter::for('geocoding', fn (Request $request) => [
            Limit::perMinute(30)->by($byUserOrIp($request)),
            Limit::perDay(500)->by($byUserOrIp($request)),
        ]);
        // Cada rota é uma chamada paga ao Google: além do limite por pessoa, há um
        // teto diário do servidor inteiro para não passar da franquia gratuita.
        RateLimiter::for('routes', fn (Request $request) => [
            Limit::perMinute(15)->by('minuto:'.$byUserOrIp($request)),
            Limit::perDay(100)->by('dia:'.$byUserOrIp($request)),
            Limit::perDay((int) config('ecomap.google.routes_daily_limit'))->by('servidor'),
        ]);
        RateLimiter::for('map', fn (Request $request) => Limit::perMinute(60)->by($byUserOrIp($request)));
    }
}
