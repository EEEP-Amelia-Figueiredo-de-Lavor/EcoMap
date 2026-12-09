<?php

namespace Database\Seeders;

use App\Models\AppSetting;
use App\Models\Permission;
use App\Models\Role;
use App\Models\User;
use App\Services\SettingsService;
use App\Support\PermissionCatalog;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Validator;
use RuntimeException;

/**
 * Dados essenciais (todos os ambientes): permissões, perfil de super
 * administrador, primeiro super administrador (lido do .env), as categorias de
 * resíduos e os textos legais iniciais, marcados como provisórios.
 */
class EssentialSeeder extends Seeder
{
    private const PROVISIONAL = '[Texto provisório — revisar] ';

    public function run(): void
    {
        $this->seedPermissionsAndRoles();
        (new EducationalTextsSeeder)->seedWasteCategories();
        $this->seedSettings();
        $this->seedSuperAdmin();
    }

    private function seedPermissionsAndRoles(): void
    {
        foreach (PermissionCatalog::all() as $slug => $data) {
            Permission::query()->updateOrCreate(['slug' => $slug], $data);
        }

        $super = Role::query()->firstOrNew(['name' => Role::SUPER_ADMIN]);
        $super->description = 'Acesso a todas as seções da área administrativa.';
        $super->is_system = true;
        $super->save();
        $super->permissions()->sync(Permission::query()->pluck('id'));
    }

    private function seedSettings(): void
    {
        foreach (SettingsService::definitions() as $key => $definition) {
            if (AppSetting::query()->whereKey($key)->exists()) {
                continue;
            }
            if ($definition['type'] === 'legal') {
                continue;
            }
            AppSetting::query()->create(['setting_key' => $key, 'value' => $definition['default'], 'group' => $definition['group']]);
        }
        (new LegalTextsSeeder)->run();
        app(SettingsService::class)->flush();
    }

    private function seedSuperAdmin(): void
    {
        $config = config('ecomap.super_admin');
        if (empty($config['email']) || empty($config['password'])) {
            $this->command?->warn('ECOMAP_SUPER_ADMIN_EMAIL/ECOMAP_SUPER_ADMIN_PASSWORD não definidos: super administrador não criado.');

            return;
        }

        if (User::withTrashed()->where('email', mb_strtolower($config['email']))->exists()) {
            return;
        }

        $validator = Validator::make(
            ['email' => $config['email'], 'password' => $config['password']],
            ['email' => ['email:rfc'], 'password' => ['string', 'min:12', 'regex:/[A-Za-z]/', 'regex:/\d/']],
        );
        if ($validator->fails()) {
            throw new RuntimeException('Super administrador inválido no .env: e-mail válido e senha com 12+ caracteres, letras e números.');
        }

        $user = new User([
            'name' => $config['name'] ?: 'Super administrador',
            'email' => mb_strtolower($config['email']),
            'password' => $config['password'],
        ]);
        $user->forceFill([
            'role_id' => Role::query()->where('name', Role::SUPER_ADMIN)->value('id'),
            'email_verified_at' => now(),
            'must_change_password' => false,
        ])->save();
    }
}
