<?php

use App\Http\Controllers\Api\V1\Admin;
use App\Http\Controllers\Api\V1\AuthController;
use App\Http\Controllers\Api\V1\CatalogController;
use App\Http\Controllers\Api\V1\CollectionPointController;
use App\Http\Controllers\Api\V1\DeviceController;
use App\Http\Controllers\Api\V1\GeocodingController;
use App\Http\Controllers\Api\V1\MeController;
use App\Http\Controllers\Api\V1\MediaController;
use App\Http\Controllers\Api\V1\RouteController;
use App\Http\Controllers\Api\V1\SuggestionController;
use App\Http\Controllers\Api\V1\TwoFactorController;
use Illuminate\Support\Facades\Route;

/*
|--------------------------------------------------------------------------
| API REST do EcoMap — prefixo /api/v1
|--------------------------------------------------------------------------
| Negar por padrão: só são públicas as rotas de categorias, pontos ativos,
| conteúdos publicados, textos legais, cadastro, login, verificação,
| redefinição de senha e desbloqueio da conta. Todo o resto exige token e, na área administrativa,
| perfil + 2FA + permissão.
*/

Route::middleware('throttle:api')->group(function () {

    // ---------------------------------------------------------------- Públicas
    Route::prefix('auth')->group(function () {
        Route::post('register', [AuthController::class, 'register'])->middleware('throttle:register');
        Route::post('login', [AuthController::class, 'login'])->middleware('throttle:auth');
        Route::post('two-factor-challenge', [AuthController::class, 'twoFactorChallenge'])->middleware('throttle:auth');
        Route::post('password/forgot', [AuthController::class, 'forgotPassword'])->middleware('throttle:codes');
        Route::post('password/reset', [AuthController::class, 'resetPassword'])->middleware('throttle:auth');
        Route::post('unlock/request', [AuthController::class, 'requestUnlock'])->middleware('throttle:codes');
        Route::post('unlock', [AuthController::class, 'unlock'])->middleware('throttle:auth');
    });

    Route::post('routes', [RouteController::class, 'store'])->middleware('throttle:routes');
    Route::get('waste-categories', [CatalogController::class, 'wasteCategories']);
    Route::get('waste-categories/{uuid}', [CatalogController::class, 'wasteCategory'])->whereUuid('uuid');
    Route::get('collection-points', [CollectionPointController::class, 'index'])->middleware('throttle:map');
    Route::get('collection-points/{uuid}', [CollectionPointController::class, 'show'])->whereUuid('uuid');
    Route::get('content-categories', [CatalogController::class, 'contentCategories']);
    Route::get('educational-contents', [CatalogController::class, 'contents']);
    Route::get('educational-contents/{slug}', [CatalogController::class, 'content']);
    Route::get('legal/{document}', [CatalogController::class, 'legal']);
    Route::get('media/covers/{educationalContent}', [MediaController::class, 'cover'])
        ->middleware('signed')->name('media.cover');

    // ------------------------------------------------------------ Autenticadas
    Route::middleware(['auth:sanctum', 'active'])->group(function () {

        // Permitidas mesmo com troca de senha pendente.
        Route::post('auth/logout', [AuthController::class, 'logout']);
        Route::get('me', [MeController::class, 'show']);
        Route::put('me/password', [MeController::class, 'password'])->middleware('throttle:auth');

        Route::middleware('password.changed')->group(function () {
            Route::post('auth/email/verify', [AuthController::class, 'verifyEmail'])->middleware('throttle:codes');
            Route::post('auth/email/resend', [AuthController::class, 'resendEmail'])->middleware('throttle:codes');

            Route::patch('me', [MeController::class, 'update']);
            Route::delete('me', [MeController::class, 'destroy'])->middleware('throttle:auth');
            Route::post('me/confirm-password', [MeController::class, 'confirmPassword'])->middleware('throttle:auth');
            Route::get('me/consents', [MeController::class, 'consents']);
            Route::patch('me/consents/{type}', [MeController::class, 'updateConsent']);

            Route::get('me/devices', [DeviceController::class, 'index']);
            Route::delete('me/devices', [DeviceController::class, 'destroyOthers']);
            Route::delete('me/devices/{uuid}', [DeviceController::class, 'destroy'])->whereUuid('uuid');

            Route::post('me/two-factor', [TwoFactorController::class, 'store']);
            Route::post('me/two-factor/confirm', [TwoFactorController::class, 'confirm'])->middleware('throttle:auth');
            Route::delete('me/two-factor', [TwoFactorController::class, 'destroy'])->middleware('throttle:auth');
            Route::post('me/two-factor/recovery-codes', [TwoFactorController::class, 'recoveryCodes']);

            Route::get('me/collection-point-suggestions', [SuggestionController::class, 'index']);
            Route::post('me/collection-point-suggestions', [SuggestionController::class, 'store'])->middleware('throttle:suggestions');
            Route::get('me/collection-point-suggestions/{uuid}', [SuggestionController::class, 'show'])->whereUuid('uuid');

            Route::middleware('throttle:geocoding')->group(function () {
                Route::get('geocoding/reverse', [GeocodingController::class, 'reverse']);
                Route::get('places/autocomplete', [GeocodingController::class, 'autocomplete']);
                Route::get('places/{placeId}', [GeocodingController::class, 'place']);
            });

            // ---------------------------------------------- Área administrativa
            Route::prefix('admin')->middleware('admin')->group(function () {
                Route::get('dashboard', [Admin\DashboardController::class, 'index']);
                Route::get('statistics', [Admin\DashboardController::class, 'statistics'])->can('statistics.view');

                // Pontos de coleta
                Route::get('collection-points', [Admin\CollectionPointController::class, 'index'])->can('collection_points.view');
                Route::get('collection-points/{collectionPoint}', [Admin\CollectionPointController::class, 'show'])->can('collection_points.view');
                Route::get('collection-points/{collectionPoint}/nearby', [Admin\CollectionPointController::class, 'nearby'])->can('collection_points.view');
                Route::post('collection-points', [Admin\CollectionPointController::class, 'store'])->can('collection_points.manage');
                Route::match(['put', 'patch'], 'collection-points/{collectionPoint}', [Admin\CollectionPointController::class, 'update'])->can('collection_points.manage');
                Route::delete('collection-points/{collectionPoint}', [Admin\CollectionPointController::class, 'destroy'])->can('collection_points.manage');
                Route::post('collection-points/{collectionPoint}/activate', [Admin\CollectionPointController::class, 'activate'])->can('collection_points.manage');
                Route::post('collection-points/{collectionPoint}/deactivate', [Admin\CollectionPointController::class, 'deactivate'])->can('collection_points.manage');
                Route::post('collection-points/{collectionPoint}/approve', [Admin\CollectionPointController::class, 'approve'])->can('collection_points.review');
                Route::post('collection-points/{collectionPoint}/reject', [Admin\CollectionPointController::class, 'reject'])->can('collection_points.review');

                // Categorias de resíduos
                Route::middleware('can:waste_categories.manage')->group(function () {
                    Route::get('waste-categories', [Admin\WasteCategoryController::class, 'index']);
                    Route::put('waste-categories/order', [Admin\WasteCategoryController::class, 'reorder']);
                    Route::post('waste-categories', [Admin\WasteCategoryController::class, 'store']);
                    Route::get('waste-categories/{wasteCategory}', [Admin\WasteCategoryController::class, 'show']);
                    Route::match(['put', 'patch'], 'waste-categories/{wasteCategory}', [Admin\WasteCategoryController::class, 'update']);
                    Route::delete('waste-categories/{wasteCategory}', [Admin\WasteCategoryController::class, 'destroy']);
                });

                // Categorias de conteúdo
                Route::middleware('can:content_categories.manage')->group(function () {
                    Route::get('content-categories', [Admin\ContentCategoryController::class, 'index']);
                    Route::post('content-categories', [Admin\ContentCategoryController::class, 'store']);
                    Route::match(['put', 'patch'], 'content-categories/{contentCategory}', [Admin\ContentCategoryController::class, 'update']);
                    Route::delete('content-categories/{contentCategory}', [Admin\ContentCategoryController::class, 'destroy']);
                });

                // Conteúdos educativos
                Route::middleware('can:contents.manage')->group(function () {
                    Route::get('educational-contents', [Admin\EducationalContentController::class, 'index']);
                    Route::post('educational-contents', [Admin\EducationalContentController::class, 'store']);
                    Route::get('educational-contents/{educationalContent}', [Admin\EducationalContentController::class, 'show']);
                    Route::match(['put', 'patch'], 'educational-contents/{educationalContent}', [Admin\EducationalContentController::class, 'update']);
                    Route::delete('educational-contents/{educationalContent}', [Admin\EducationalContentController::class, 'destroy']);
                    Route::post('educational-contents/{educationalContent}/status', [Admin\EducationalContentController::class, 'status']);
                    Route::post('educational-contents/{educationalContent}/cover', [Admin\EducationalContentController::class, 'cover']);
                    Route::delete('educational-contents/{educationalContent}/cover', [Admin\EducationalContentController::class, 'removeCover']);
                });

                // Usuários
                Route::get('users', [Admin\UserController::class, 'index'])->can('users.view');
                Route::get('users/{user}', [Admin\UserController::class, 'show'])->can('users.view');
                Route::post('users/{user}/suspend', [Admin\UserController::class, 'suspend'])->middleware(['can:users.manage', 'password.confirmed']);
                Route::post('users/{user}/reactivate', [Admin\UserController::class, 'reactivate'])->middleware(['can:users.manage', 'password.confirmed']);

                // Administradores e perfis
                Route::put('users/{user}/role', [Admin\UserController::class, 'grantRole'])->middleware(['can:admins.manage', 'password.confirmed']);
                Route::delete('users/{user}/role', [Admin\UserController::class, 'revokeRole'])->middleware(['can:admins.manage', 'password.confirmed']);
                Route::delete('users/{user}/devices', [Admin\UserController::class, 'disconnectDevices'])->middleware(['can:admins.manage', 'password.confirmed']);

                Route::get('roles', [Admin\RoleController::class, 'index'])->middleware('can:roles.view');
                Route::get('permissions', [Admin\RoleController::class, 'permissions'])->middleware('can:roles.manage');
                Route::post('roles', [Admin\RoleController::class, 'store'])->middleware(['can:roles.manage', 'password.confirmed']);
                Route::match(['put', 'patch'], 'roles/{role}', [Admin\RoleController::class, 'update'])->middleware(['can:roles.manage', 'password.confirmed']);
                Route::delete('roles/{role}', [Admin\RoleController::class, 'destroy'])->middleware(['can:roles.manage', 'password.confirmed']);

                // Histórico e configurações
                Route::get('activity-logs', [Admin\ActivityLogController::class, 'index'])->can('activity_logs.view');
                Route::get('settings', [Admin\SettingsController::class, 'show'])->can('settings.manage');
                Route::put('settings', [Admin\SettingsController::class, 'update'])->middleware(['can:settings.manage', 'password.confirmed']);
            });
        });
    });
});
