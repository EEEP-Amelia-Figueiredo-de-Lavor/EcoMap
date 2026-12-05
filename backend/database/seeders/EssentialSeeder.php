<?php

namespace Database\Seeders;

use App\Models\AppSetting;
use App\Models\Permission;
use App\Models\Role;
use App\Models\User;
use App\Models\WasteCategory;
use App\Services\SettingsService;
use App\Support\PermissionCatalog;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Validator;
use RuntimeException;

/**
 * Dados essenciais (todos os ambientes): permissões, perfil de super
 * administrador, primeiro super administrador (lido do .env), as 7 categorias
 * de resíduos do design e os textos legais iniciais, marcados como provisórios.
 */
class EssentialSeeder extends Seeder
{
    private const PROVISIONAL = '[Texto provisório — revisar] ';

    public function run(): void
    {
        $this->seedPermissionsAndRoles();
        $this->seedWasteCategories();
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

    /** Nome, slug, cor e ícone exatamente como em docs/design/README.md (seção 2.2). */
    private function seedWasteCategories(): void
    {
        $categories = [
            ['Papel', 'papel', '#0596FF', 'paper', 'none',
                'Descarte papéis limpos e secos, como folhas, jornais, revistas e caixas desmontadas. Papéis engordurados, molhados ou sujos de comida não são recicláveis.',
                'O papel descartado no lixo comum ocupa espaço em aterros. Reciclar reduz o corte de árvores e o consumo de água e energia na produção.'],
            ['Metal', 'metal', '#FFD600', 'metal', 'low',
                'Descarte latas de alumínio e de aço vazias e limpas, tampas e pequenos objetos de metal. Amasse as latas para ocupar menos espaço.',
                'Latas e objetos cortantes podem causar ferimentos. Recipientes abertos acumulam água e favorecem a proliferação de mosquitos.'],
            ['Vidro', 'vidro', '#6CC823', 'glass', 'low',
                'Descarte garrafas, potes e frascos de vidro vazios e limpos. Embale cacos em papel grosso ou caixa e identifique como vidro quebrado.',
                'Cacos de vidro descartados de forma incorreta podem ferir as pessoas que fazem a coleta. O vidro é 100% reciclável.'],
            ['Plástico e derivados', 'plastico-e-derivados', '#FF0000', 'plastic', 'low',
                'Descarte embalagens plásticas vazias e limpas, como garrafas PET, potes e sacolas. Retire restos de alimento antes de descartar.',
                'O plástico leva centenas de anos para se decompor e se fragmenta em microplásticos que contaminam a água, o solo e os alimentos.'],
            ['Eletrônicos e recarregáveis', 'eletronicos-e-recarregaveis', '#FF8A00', 'electronics', 'high',
                'Leve aparelhos eletrônicos, pilhas e baterias a pontos de coleta específicos. Não descarte no lixo comum nem desmonte baterias.',
                'Pilhas, baterias e eletrônicos contêm metais pesados, como chumbo, cádmio e mercúrio, que contaminam o solo e a água e fazem mal à saúde.'],
            ['Matéria orgânica', 'materia-organica', '#5B2C00', 'organic', 'low',
                'Restos de frutas, verduras, cascas de ovo e borra de café podem ir para a compostagem. Separe-os dos recicláveis.',
                'Restos orgânicos misturados ao lixo comum geram chorume e gases de efeito estufa nos aterros e atraem animais transmissores de doenças.'],
            ['Madeira', 'madeira', '#000000', 'wood', 'low',
                'Descarte madeira limpa, sem tinta, verniz ou pregos, em pontos que aceitem esse material. Móveis grandes podem ir para coleta de volumosos.',
                'Madeira tratada com produtos químicos libera substâncias tóxicas quando queimada. Pregos e farpas podem causar ferimentos.'],
        ];

        foreach ($categories as $order => [$name, $slug, $color, $icon, $hazard, $guidance, $risks]) {
            $category = WasteCategory::withTrashed()->firstOrNew(['slug' => $slug]);
            if ($category->exists) {
                continue;
            }
            $category->fill([
                'name' => $name,
                'slug' => $slug,
                'color_hex' => $color,
                'icon_key' => $icon,
                'hazard_level' => $hazard,
                'disposal_guidance' => self::PROVISIONAL.$guidance,
                'health_risk_notes' => self::PROVISIONAL.$risks,
                'is_active' => true,
                'sort_order' => $order + 1,
            ])->save();
        }
    }

    private function seedSettings(): void
    {
        foreach (SettingsService::definitions() as $key => $definition) {
            if (AppSetting::query()->whereKey($key)->exists()) {
                continue;
            }
            $value = $definition['default'];
            if ($definition['type'] === 'legal') {
                $value = ['version' => '0.1', 'body' => $this->legalText($key)];
            }
            AppSetting::query()->create(['setting_key' => $key, 'value' => $value, 'group' => $definition['group']]);
        }
        app(SettingsService::class)->flush();
    }

    private function legalText(string $key): string
    {
        $notice = "**TEXTO PROVISÓRIO — revisar com o jurídico antes da produção.**\n\n";

        if ($key === 'legal.terms_of_use') {
            return $notice.<<<'MD'
# Termos de uso do EcoMap

1. O EcoMap ajuda você a encontrar pontos de coleta e a descartar resíduos corretamente.
2. As informações dos pontos de coleta são cadastradas pela equipe do EcoMap ou sugeridas por usuários e avaliadas antes de aparecer no mapa.
3. Ao sugerir um ponto, você declara que as informações enviadas são verdadeiras, até onde sabe.
4. É proibido usar o EcoMap para enviar informações falsas, ofensivas ou que violem direitos de terceiros.
5. A equipe pode suspender contas que descumpram estes termos.
6. Estes termos podem mudar. Quando isso acontecer, o app vai mostrar a nova versão.
MD;
        }

        return $notice.<<<'MD'
# Política de privacidade do EcoMap

## O que guardamos
- Nome, e-mail e senha (guardada só em forma criptografada), para criar e proteger sua conta.
- CPF (opcional), guardado criptografado, usado só para identificar você e permitir o login por CPF.
- Telefone (opcional).
- Os pontos de coleta que você sugerir.
- O registro dos termos que você aceitou, com data, versão e endereço IP.

## O que não guardamos
- Sua localização. Ela é usada só para mostrar os pontos perto de você e não fica guardada.

## Seus direitos
Pelo app, você vê os dados que guardamos, corrige seus dados, revoga consentimentos opcionais e exclui sua conta.
Ao excluir a conta, seus dados pessoais são apagados ou anonimizados; os pontos que você sugeriu e já foram aprovados continuam no mapa, sem o seu nome.
MD;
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
