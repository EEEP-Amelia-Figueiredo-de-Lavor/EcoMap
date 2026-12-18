<?php

use App\Services\GoogleMapsService;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

return new class extends Migration
{
    /** Centro de Iguatu (CE), usado para orientar a busca do Google. */
    private const CENTER = [-6.3625, -39.2980];

    /** Distância máxima (m) entre o resultado do Google e a posição esperada. */
    private const MAX_DISTANCE_M = 400;

    /**
     * Mais pontos de coleta de Iguatu (CE), do levantamento de informações
     * públicas da equipe (dezembro de 2026).
     *
     * Mesma regra da migration anterior: a posição vem da busca do Google do
     * servidor e só é aceita a até 400 m da posição esperada (approx). Pontos
     * cujo recebimento ainda precisa ser confirmado ('confirm') entram sempre
     * pendentes, para um administrador conferir antes de publicar.
     *
     * Também completa dois pontos já cadastrados: o telefone da Sucata o Tom e
     * o endereço certo do Sucatão (BR-122, 3581, João Paulo).
     */
    public function up(): void
    {
        // Banco recém-criado (instalação nova ou testes): ainda sem categorias.
        if (! DB::table('waste_categories')->exists()) {
            return;
        }

        $categories = DB::table('waste_categories')->pluck('id', 'slug');

        $this->fixExisting($categories->all());

        foreach ($this->points() as $point) {
            $exists = DB::table('collection_points')
                ->where('name', $point['name'])
                ->where('city', 'Iguatu')
                ->exists();
            if ($exists) {
                continue;
            }

            $found = $this->locate($point['search'], $point['approx']);
            $now = now();

            $id = DB::table('collection_points')->insertGetId([
                'uuid' => (string) Str::uuid(),
                'name' => $point['name'],
                'description' => $point['description'],
                'point_type' => $point['type'],
                'status' => $found && empty($point['confirm']) ? 'active' : 'pending',
                'phone' => $point['phone'] ?? null,
                'street' => $point['street'],
                'number' => $point['number'],
                'complement' => $point['complement'] ?? null,
                'neighborhood' => $point['neighborhood'] ?? null,
                'city' => 'Iguatu',
                'state' => 'CE',
                'postal_code' => null,
                'latitude' => $found['latitude'] ?? $point['approx'][0],
                'longitude' => $found['longitude'] ?? $point['approx'][1],
                'google_place_id' => $found['place_id'] ?? null,
                'created_at' => $now,
                'updated_at' => $now,
            ]);

            $this->attach($id, $point['categories'], $categories->all());
            $this->schedule($id, $point['schedules'] ?? []);
        }
    }

    /** Dados não são removidos ao reverter. */
    public function down(): void {}

    /**
     * Completa pontos da migration anterior. Só altera o que ainda está como
     * foi cadastrado, para não desfazer ajustes de um administrador.
     *
     * @param  array<string, int>  $categories
     */
    private function fixExisting(array $categories): void
    {
        DB::table('collection_points')
            ->where('name', 'Sucata o Tom')->where('city', 'Iguatu')->whereNull('phone')
            ->update(['phone' => '(88) 99999-3237', 'updated_at' => now()]);

        // O "Sucatão" foi cadastrado num endereço de catálogo (Rua K, 171).
        // O levantamento achou o endereço e o telefone certos.
        $old = DB::table('collection_points')
            ->where('name', 'Sucatão')->where('city', 'Iguatu')->where('street', 'Rua K')
            ->first();
        if (! $old) {
            return;
        }

        $point = $this->sucatao();
        $found = $this->locate($point['search'], $point['approx']);
        DB::table('collection_points')->where('id', $old->id)->update([
            'name' => $point['name'],
            'description' => $point['description'],
            'status' => $found ? 'active' : 'pending',
            'phone' => $point['phone'],
            'street' => $point['street'],
            'number' => $point['number'],
            'complement' => null,
            'neighborhood' => $point['neighborhood'],
            'postal_code' => null,
            'latitude' => $found['latitude'] ?? $point['approx'][0],
            'longitude' => $found['longitude'] ?? $point['approx'][1],
            'google_place_id' => $found['place_id'] ?? null,
            'updated_at' => now(),
        ]);
        DB::table('collection_point_waste_categories')->where('collection_point_id', $old->id)->delete();
        $this->attach($old->id, $point['categories'], $categories);
    }

    /**
     * @param  array<string, string|null>  $wanted
     * @param  array<string, int>  $categories
     */
    private function attach(int $pointId, array $wanted, array $categories): void
    {
        foreach ($wanted as $slug => $conditions) {
            if (! isset($categories[$slug])) {
                continue;
            }
            DB::table('collection_point_waste_categories')->insert([
                'collection_point_id' => $pointId,
                'waste_category_id' => $categories[$slug],
                'conditions' => $conditions,
                'created_at' => now(),
            ]);
        }
    }

    /** @param  list<array{0: list<int>, 1: string, 2: string}>  $schedules  [dias (0 = domingo), abre, fecha] */
    private function schedule(int $pointId, array $schedules): void
    {
        foreach ($schedules as [$days, $opens, $closes]) {
            foreach ($days as $day) {
                DB::table('collection_point_schedules')->insert([
                    'collection_point_id' => $pointId,
                    'weekday' => $day,
                    'opens_at' => $opens,
                    'closes_at' => $closes,
                    'created_at' => now(),
                    'updated_at' => now(),
                ]);
            }
        }
    }

    /**
     * Procura o endereço no Google. Só aceita resultado perto da posição
     * esperada e com place_id ainda não usado. Qualquer falha devolve null.
     *
     * @param  array{0: float, 1: float}  $approx
     * @return array{latitude: float, longitude: float, place_id: string}|null
     */
    private function locate(string $search, array $approx): ?array
    {
        if (! config('ecomap.google.server_key')) {
            return null;
        }

        try {
            $maps = app(GoogleMapsService::class);
            $first = $maps->autocomplete($search, null, self::CENTER[0], self::CENTER[1])[0] ?? null;
            if (! $first) {
                return null;
            }
            $place = $maps->placeDetails($first['place_id'], null);
        } catch (Throwable) {
            return null;
        }

        $lat = $place['latitude'] ?? null;
        $lng = $place['longitude'] ?? null;
        $placeId = $place['place_id'] ?? null;
        if (! is_numeric($lat) || ! is_numeric($lng) || ! $placeId) {
            return null;
        }
        if ($this->distanceM((float) $lat, (float) $lng, $approx[0], $approx[1]) > self::MAX_DISTANCE_M) {
            return null;
        }
        if (DB::table('collection_points')->where('google_place_id', $placeId)->exists()) {
            return null;
        }

        return ['latitude' => (float) $lat, 'longitude' => (float) $lng, 'place_id' => $placeId];
    }

    /** Distância em metros entre dois pontos (haversine). */
    private function distanceM(float $lat1, float $lng1, float $lat2, float $lng2): float
    {
        $dLat = deg2rad($lat2 - $lat1);
        $dLng = deg2rad($lng2 - $lng1);
        $a = sin($dLat / 2) ** 2 + cos(deg2rad($lat1)) * cos(deg2rad($lat2)) * sin($dLng / 2) ** 2;

        return 6371000 * 2 * atan2(sqrt($a), sqrt(1 - $a));
    }

    private const WEEKDAYS = [1, 2, 3, 4, 5];

    /** @return array<string, mixed> */
    private function sucatao(): array
    {
        return [
            'name' => 'Sucatão Aços Metálicos',
            'description' => 'Ferro-velho que recebe sucata de ferro e aço. Para outros metais, ligue antes para confirmar.',
            'phone' => '(85) 98815-7747',
            'street' => 'BR-122', 'number' => '3581', 'neighborhood' => 'João Paulo',
            'search' => 'Sucatão Aços Metálicos, BR-122, 3581, Iguatu - CE',
            'approx' => [-6.3323983, -39.3216081],
            'categories' => ['metal' => 'Ferro e aço. Outros metais: confirme por telefone'],
        ];
    }

    /** @return list<array<string, mixed>> */
    private function points(): array
    {
        return [
            [
                'name' => 'R S Nogueira Reciclagem',
                'type' => 'company',
                'description' => 'Triagem e recuperação de recicláveis, com destaque para plásticos, garrafas e latas. Entregue o material limpo e seco e ligue antes para confirmar o que recebem.',
                'phone' => '(88) 99696-6520',
                'street' => 'Rua Doutor José Holanda Montenegro', 'number' => '236', 'complement' => 'Galpão 01', 'neighborhood' => 'Veneza',
                'search' => 'R S Nogueira Reciclagem, Rua Doutor José Holanda Montenegro, 236, Iguatu - CE',
                'approx' => [-6.3647151, -39.3029777],
                'categories' => [
                    'plastico-e-derivados' => 'Plásticos e garrafas PET, limpos e secos',
                    'metal' => 'Latas',
                    'papel' => 'Papel e papelão: confirme antes por telefone',
                ],
                'schedules' => [[self::WEEKDAYS, '07:00', '17:00']],
            ],
            [
                'name' => 'Recicle Pimentel',
                'type' => 'company',
                'description' => 'Ponto de reciclagem geral. Ligue ou passe antes para confirmar quais materiais recebem.',
                'street' => 'Rua Floriano Peixoto', 'number' => '260', 'neighborhood' => 'Jardim Iguatu',
                'search' => 'Recicle Pimentel, Rua Floriano Peixoto, 260, Iguatu - CE',
                'approx' => [-6.3603076, -39.2976517],
                'categories' => [
                    'papel' => null,
                    'plastico-e-derivados' => null,
                    'metal' => null,
                ],
                'schedules' => [[self::WEEKDAYS, '07:00', '17:00'], [[6], '07:00', '12:00']],
                'confirm' => true,
            ],
            [
                'name' => 'ASCMARI – Associação de Catadores de Iguatu',
                'type' => 'cooperative',
                'description' => 'Associação de Catadores e Catadoras de Materiais Recicláveis de Iguatu, contratada pela Prefeitura para a coleta seletiva, o transporte e a triagem dos recicláveis secos. Confirme se recebe entrega direta.',
                'street' => 'Rua Sul', 'number' => '330', 'neighborhood' => 'Chapadinha',
                'search' => 'ASCMARI, Rua Sul, 330, Chapadinha, Iguatu - CE',
                'approx' => [-6.3759318, -39.2649371],
                'categories' => [
                    'papel' => 'Papel e papelão limpos e secos',
                    'plastico-e-derivados' => 'Plásticos e PET limpos e secos',
                    'metal' => 'Latas',
                ],
                'confirm' => true,
            ],
            [
                'name' => 'CORRAJ – Consórcio de Resíduos do Alto Jaguaribe',
                'type' => 'public_agency',
                'description' => 'Consórcio Regional de Resíduos Sólidos do Alto Jaguaribe, parceiro da Prefeitura e da ASCMARI na coleta seletiva e na triagem. Confirme antes se recebe entrega direta e quais materiais.',
                'street' => 'Rua Professor João Coelho', 'number' => '252', 'neighborhood' => 'Jardim Iguatu',
                'search' => 'CORRAJ, Rua Professor João Coelho, 252, Iguatu - CE',
                'approx' => [-6.3635615, -39.3021715],
                'categories' => [
                    'papel' => null,
                    'plastico-e-derivados' => null,
                    'metal' => null,
                ],
                'confirm' => true,
            ],
            [
                'name' => 'Sucata do Nicael',
                'type' => 'company',
                'description' => 'Ferro-velho que recebe sucata e metais.',
                'phone' => '(88) 98848-8625',
                'street' => 'Rua Wilson Roriz', 'number' => '01', 'complement' => 'Esquina com a Rua Santo Antônio',
                'search' => 'Sucata do Nicael, Rua Wilson Roriz, Iguatu - CE',
                'approx' => [-6.3718937, -39.2988054],
                'categories' => ['metal' => null],
                'schedules' => [
                    [self::WEEKDAYS, '07:30', '11:30'],
                    [self::WEEKDAYS, '13:30', '17:30'],
                    [[6], '07:30', '12:30'],
                ],
            ],
            [
                'name' => 'Zé da Sucata',
                'type' => 'company',
                'description' => 'Ferro-velho que recebe sucata e metais.',
                'street' => 'Rua Wilson Roriz', 'number' => '105', 'neighborhood' => 'Cocobó',
                'search' => 'Zé da Sucata, Rua Wilson Roriz, 105, Iguatu - CE',
                'approx' => [-6.3718937, -39.2988054],
                'categories' => ['metal' => null],
                'schedules' => [[self::WEEKDAYS, '07:00', '17:30'], [[6], '07:00', '13:00']],
            ],
        ];
    }
};
