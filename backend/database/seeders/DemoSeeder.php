<?php

namespace Database\Seeders;

use App\Enums\CollectionPointStatus;
use App\Enums\ConsentType;
use App\Enums\ContentStatus;
use App\Enums\PointType;
use App\Models\CollectionPoint;
use App\Models\ContentCategory;
use App\Models\EducationalContent;
use App\Models\Permission;
use App\Models\Role;
use App\Models\User;
use App\Models\WasteCategory;
use App\Support\PermissionCatalog;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;
use RuntimeException;

/**
 * Dados de EXEMPLO, sempre identificados como fictícios:
 * - pontos e conteúdos com nome iniciado por [EXEMPLO];
 * - usuários com e-mail no domínio example.com (RFC 2606);
 * - coordenadas em torno de DEMO_MAP_CENTER_LAT/DEMO_MAP_CENTER_LNG, endereços genéricos.
 * Bloqueado em produção.
 */
class DemoSeeder extends Seeder
{
    public function run(): void
    {
        if (app()->environment('production')) {
            throw new RuntimeException('DemoSeeder não pode ser executado em produção.');
        }

        $lat = config('ecomap.demo.center_lat');
        $lng = config('ecomap.demo.center_lng');
        if (! is_numeric($lat) || ! is_numeric($lng)) {
            throw new RuntimeException('Defina DEMO_MAP_CENTER_LAT e DEMO_MAP_CENTER_LNG no .env para gerar os pontos de exemplo.');
        }

        $this->call(EssentialSeeder::class);

        $password = Str::password(16, symbols: false);
        $users = $this->seedUsers($password);
        $this->seedPoints((float) $lat, (float) $lng, $users);
        $this->seedContents();

        $this->command?->info('Dados de exemplo criados. Senha dos usuários @example.com: '.$password);
        $this->command?->warn('O moderador de exemplo precisa configurar a verificação em duas etapas no primeiro acesso.');
    }

    /** @return list<User> */
    private function seedUsers(string $password): array
    {
        $moderatorRole = Role::query()->firstOrCreate(['name' => 'Moderador'], ['description' => 'Avalia sugestões de pontos e acompanha as estatísticas.']);
        $moderatorRole->permissions()->sync(Permission::query()->whereIn('slug', PermissionCatalog::moderator())->pluck('id'));

        $citizens = [];
        foreach ([['Cidadã de Exemplo Um', 'cidada1@example.com'], ['Cidadão de Exemplo Dois', 'cidadao2@example.com'], ['Cidadã de Exemplo Três', 'cidada3@example.com']] as [$name, $email]) {
            $citizens[] = $this->user($name, $email, $password);
        }

        $moderator = $this->user('Moderador de Exemplo', 'moderador@example.com', $password);
        $moderator->forceFill(['role_id' => $moderatorRole->id])->save();

        return $citizens;
    }

    private function user(string $name, string $email, string $password): User
    {
        $user = User::query()->where('email', $email)->first();
        if ($user) {
            $user->forceFill(['password' => $password])->save();

            return $user;
        }

        $user = new User(['name' => $name, 'email' => $email, 'password' => $password]);
        $user->forceFill(['email_verified_at' => now()])->save();
        foreach ([ConsentType::TermsOfUse, ConsentType::PrivacyPolicy] as $type) {
            $user->consents()->create(['consent_type' => $type, 'document_version' => '0.1', 'granted_at' => now()]);
        }

        return $user;
    }

    /** @param list<User> $citizens */
    private function seedPoints(float $lat, float $lng, array $citizens): void
    {
        if (CollectionPoint::query()->where('name', 'like', '[EXEMPLO]%')->exists()) {
            return;
        }

        $categories = WasteCategory::query()->pluck('id', 'slug');
        $types = PointType::cases();

        // [nome, deslocamento em metros (norte, leste), categorias e condições, situação, horários]
        $points = [
            ['Ecoponto Central', [120, -80], ['papel' => null, 'metal' => null, 'vidro' => null, 'plastico-e-derivados' => null], 'active', 'weekdays'],
            ['Cooperativa de Reciclagem', [-450, 300], ['papel' => null, 'plastico-e-derivados' => 'Somente embalagens limpas', 'metal' => null], 'active', 'split'],
            ['Farmácia do Bairro', [800, 650], ['eletronicos-e-recarregaveis' => 'Apenas pilhas e baterias pequenas'], 'active', 'long'],
            ['Supermercado Coleta Seletiva', [-900, -700], ['vidro' => null, 'plastico-e-derivados' => null, 'metal' => 'Somente latas'], 'active', 'everyday'],
            ['Ponto de Eletrônicos', [1500, -200], ['eletronicos-e-recarregaveis' => null], 'active', 'weekdays'],
            ['Horta Comunitária', [-1300, 1100], ['materia-organica' => 'Só restos de frutas e verduras'], 'active', 'saturday'],
            ['Marcenaria Parceira', [2100, 1400], ['madeira' => 'Sem pregos, tinta ou verniz'], 'active', 'none'],
            ['Posto de Entrega Voluntária', [300, 1800], ['papel' => null, 'vidro' => null], 'active', 'everyday'],
            ['Escola Parceira', [-2000, -300], ['papel' => 'Apenas papel de escritório', 'plastico-e-derivados' => 'Somente tampinhas'], 'active', 'weekdays'],
            ['Órgão Público Municipal', [2600, -1700], ['eletronicos-e-recarregaveis' => null, 'metal' => null], 'inactive', 'weekdays'],
            ['Mercadinho da Esquina', [140, -60], ['plastico-e-derivados' => null], 'pending', 'none'],
            ['Igreja do Bairro', [-1600, 2200], ['papel' => null, 'vidro' => null], 'pending', 'saturday'],
            ['Ferro-velho', [3100, 900], ['metal' => null], 'pending', 'weekdays'],
        ];

        foreach ($points as $i => [$name, [$north, $east], $accepts, $status, $schedule]) {
            $pLat = $lat + $north / 111320;
            $pLng = $lng + $east / (111320 * cos(deg2rad($lat)));

            $point = new CollectionPoint([
                'name' => "[EXEMPLO] {$name}",
                'description' => '[EXEMPLO] Ponto fictício criado para testes do EcoMap. Não corresponde a um local real.',
                'point_type' => $types[$i % count($types)],
                'street' => 'Rua de Exemplo',
                'number' => (string) (100 + $i * 10),
                'neighborhood' => 'Bairro de Exemplo',
                'city' => 'Cidade de Exemplo',
                'state' => 'EX',
                'latitude' => round($pLat, 7),
                'longitude' => round($pLng, 7),
                'website' => $i % 3 === 0 ? 'https://example.com' : null,
            ]);
            $point->status = CollectionPointStatus::from($status);
            if ($status === 'pending') {
                $point->submitted_by_user_id = $citizens[$i % count($citizens)]->id;
            }
            $point->save();

            $sync = [];
            foreach ($accepts as $slug => $conditions) {
                $sync[$categories[$slug]] = ['conditions' => $conditions, 'created_at' => now()];
            }
            $point->wasteCategories()->sync($sync);

            foreach ($this->schedule($schedule) as $interval) {
                $point->schedules()->create($interval);
            }
        }
    }

    /** @return list<array{weekday: int, opens_at: string, closes_at: string}> */
    private function schedule(string $kind): array
    {
        $rows = [];
        foreach (range(0, 6) as $day) {
            $rows = array_merge($rows, match ($kind) {
                'weekdays' => $day >= 1 && $day <= 5 ? [['weekday' => $day, 'opens_at' => '08:00', 'closes_at' => '17:00']] : [],
                'split' => $day >= 1 && $day <= 6 ? [
                    ['weekday' => $day, 'opens_at' => '08:00', 'closes_at' => '12:00'],
                    ['weekday' => $day, 'opens_at' => '14:00', 'closes_at' => '18:00'],
                ] : [],
                'long' => [['weekday' => $day, 'opens_at' => '07:00', 'closes_at' => '22:00']],
                'everyday' => [['weekday' => $day, 'opens_at' => '08:00', 'closes_at' => '20:00']],
                'saturday' => $day === 6 ? [['weekday' => 6, 'opens_at' => '08:00', 'closes_at' => '12:00']] : [],
                default => [],
            });
        }

        return $rows;
    }

    private function seedContents(): void
    {
        $categories = [];
        foreach ([['Descarte correto', 'descarte-correto'], ['Saúde e meio ambiente', 'saude-e-meio-ambiente'], ['Reciclagem', 'reciclagem']] as $i => [$name, $slug]) {
            $categories[$slug] = ContentCategory::query()->firstOrCreate(['slug' => $slug], ['name' => $name, 'sort_order' => $i + 1, 'is_active' => true]);
        }

        $contents = [
            ['descarte-correto', 'Como separar o lixo em casa', 'Um passo a passo simples para separar recicláveis, orgânicos e rejeitos.'],
            ['saude-e-meio-ambiente', 'Por que pilhas não vão no lixo comum', 'Entenda os riscos dos metais pesados para a saúde e o meio ambiente.'],
            ['reciclagem', 'O caminho do vidro depois da coleta', 'Do ponto de coleta à nova embalagem: como o vidro é reciclado.'],
        ];

        foreach ($contents as [$category, $title, $summary]) {
            $fullTitle = "[EXEMPLO] {$title}";
            if (EducationalContent::withTrashed()->where('title', $fullTitle)->exists()) {
                continue;
            }

            $content = new EducationalContent([
                'content_category_id' => $categories[$category]->id,
                'title' => $fullTitle,
                'slug' => Str::slug("exemplo {$title}"),
                'summary' => "[EXEMPLO] {$summary}",
                'body' => "**Conteúdo de exemplo, fictício, criado para testes do EcoMap.**\n\n## {$title}\n\n{$summary}\n\nEste texto será substituído por um conteúdo revisado e com fonte real.\n\n- Item de exemplo um\n- Item de exemplo dois",
                'source_reference' => '[EXEMPLO] Fonte fictícia — substituir por referência real',
                'reading_time_minutes' => 2,
            ]);
            $content->status = ContentStatus::Published;
            $content->published_at = now();
            $content->save();
        }
    }
}
