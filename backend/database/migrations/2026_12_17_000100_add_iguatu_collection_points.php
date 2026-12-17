<?php

use App\Services\GoogleMapsService;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

return new class extends Migration
{
    /** Centro de Iguatu (CE), usado para orientar a busca do Google. */
    private const CENTER = [-6.3625, -39.2980];

    /**
     * Pontos de coleta de Iguatu (CE) levantados pela equipe.
     *
     * A posição vem da busca do Google do servidor. Quando o Google acha o
     * local em Iguatu, o ponto entra ativo. Se não achar (ou o servidor não
     * tiver a chave), entra pendente com uma posição aproximada da rua, para
     * um administrador ajustar o pino no app e aprovar.
     */
    public function up(): void
    {
        // Banco recém-criado (instalação nova ou testes): ainda sem categorias.
        if (! DB::table('waste_categories')->exists()) {
            return;
        }

        $categories = DB::table('waste_categories')->pluck('id', 'slug');

        foreach ($this->points() as $point) {
            $exists = DB::table('collection_points')
                ->where('name', $point['name'])
                ->where('city', 'Iguatu')
                ->exists();
            if ($exists) {
                continue;
            }

            $found = $this->locate($point['search']);
            $now = now();

            $id = DB::table('collection_points')->insertGetId([
                'uuid' => (string) Str::uuid(),
                'name' => $point['name'],
                'description' => $point['description'],
                'point_type' => $point['type'],
                'status' => $found ? 'active' : 'pending',
                'phone' => $point['phone'] ?? null,
                'street' => $point['street'],
                'number' => $point['number'],
                'complement' => $point['complement'] ?? null,
                'neighborhood' => $point['neighborhood'],
                'city' => 'Iguatu',
                'state' => 'CE',
                'postal_code' => $point['postal_code'] ?? null,
                'latitude' => $found['latitude'] ?? $point['approx'][0],
                'longitude' => $found['longitude'] ?? $point['approx'][1],
                'google_place_id' => $found['place_id'] ?? null,
                'created_at' => $now,
                'updated_at' => $now,
            ]);

            foreach ($point['categories'] as $slug => $conditions) {
                if (! isset($categories[$slug])) {
                    continue;
                }
                DB::table('collection_point_waste_categories')->insert([
                    'collection_point_id' => $id,
                    'waste_category_id' => $categories[$slug],
                    'conditions' => $conditions,
                    'created_at' => $now,
                ]);
            }
        }
    }

    /** Dados não são removidos ao reverter. */
    public function down(): void {}

    /**
     * Procura o endereço no Google. Só aceita resultado dentro de Iguatu e
     * com place_id ainda não usado. Qualquer falha devolve null (pino aproximado).
     *
     * @return array{latitude: float, longitude: float, place_id: string}|null
     */
    private function locate(string $search): ?array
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
        // Caixa folgada em volta de Iguatu: descarta resultado de outra cidade.
        if ($lat < -6.60 || $lat > -6.15 || $lng < -39.55 || $lng > -39.05) {
            return null;
        }
        if (DB::table('collection_points')->where('google_place_id', $placeId)->exists()) {
            return null;
        }

        return ['latitude' => (float) $lat, 'longitude' => (float) $lng, 'place_id' => $placeId];
    }

    /** @return list<array<string, mixed>> */
    private function points(): array
    {
        return [
            [
                'name' => 'TIM Iguatu',
                'type' => 'retail',
                'description' => 'Loja da TIM com urna do programa Recarregue o Planeta. Recebe celulares sem uso e acessórios (carregadores, fones, cabos), chips e baterias.',
                'street' => 'Rua Floriano Peixoto', 'number' => '651', 'neighborhood' => 'Centro',
                'search' => 'TIM, Rua Floriano Peixoto, 651, Iguatu - CE',
                'approx' => [-6.3603076, -39.2976517],
                'categories' => ['eletronicos-e-recarregaveis' => 'Celulares, carregadores, fones, cabos, chips e baterias'],
            ],
            [
                'name' => 'Magazine Luiza Iguatu',
                'type' => 'retail',
                'description' => 'Recebe lixo eletrônico de clientes e não clientes, sem custo. O material é recolhido pela ABREE e enviado para reciclagem.',
                'phone' => '(88) 3582-7600',
                'street' => 'Rua Gustavo Correia', 'number' => '28', 'neighborhood' => 'Centro', 'postal_code' => '63500029',
                'search' => 'Magazine Luiza, Rua Gustavo Correia, 28, Iguatu - CE',
                'approx' => [-6.3629676, -39.2986318],
                'categories' => ['eletronicos-e-recarregaveis' => 'Celulares, notebooks, carregadores e outros eletrônicos'],
            ],
            [
                'name' => 'O Boticário Iguatu',
                'type' => 'retail',
                'description' => 'Ponto do Boti Recicla: recebe embalagens vazias de cosméticos e produtos de higiene de qualquer marca, de plástico ou de vidro.',
                'street' => 'Rua Epitácio Pessoa', 'number' => '122', 'neighborhood' => 'Centro', 'postal_code' => '63500044',
                'search' => 'O Boticário, Rua Epitácio Pessoa, 122, Iguatu - CE',
                'approx' => [-6.3621064, -39.2979684],
                'categories' => [
                    'plastico-e-derivados' => 'Só embalagens vazias de cosméticos e higiene',
                    'vidro' => 'Só frascos vazios de cosméticos e perfumes',
                ],
            ],
            [
                'name' => 'Sucata o Tom',
                'type' => 'company',
                'description' => 'Ferro-velho que recebe sucata e metais.',
                'street' => 'Avenida Presidente Eurico Dutra (CE-375)', 'number' => '218', 'neighborhood' => 'Altiplano', 'postal_code' => '63505562',
                'search' => 'Sucata o Tom, Avenida Presidente Eurico Dutra, 218, Iguatu - CE',
                'approx' => [-6.3835946, -39.3088852],
                'categories' => ['metal' => null],
            ],
            [
                'name' => 'Sucatão',
                'type' => 'company',
                'description' => 'Ferro-velho que recebe sucata e metais.',
                'street' => 'Rua K', 'number' => '171', 'neighborhood' => 'Areias II',
                'search' => 'Sucatão, Rua K, 171, Areias II, Iguatu - CE',
                'approx' => [-6.3517061, -39.3069221],
                'categories' => ['metal' => null],
            ],
            [
                'name' => 'Saco Plast (Athos)',
                'type' => 'company',
                'description' => 'Recebe plásticos e lixo eletrônico. Não recebe madeira, copos descartáveis nem embalagens de bolo.',
                'street' => 'Avenida Doutor José Holanda Montenegro', 'number' => '2379', 'complement' => 'Em frente ao SB', 'neighborhood' => 'Bastiana',
                'search' => 'Avenida Doutor José Holanda Montenegro, 2379, Iguatu - CE',
                'approx' => [-6.3640580, -39.2977320],
                'categories' => [
                    'plastico-e-derivados' => 'Não recebe copos descartáveis nem embalagens de bolo',
                    'eletronicos-e-recarregaveis' => null,
                ],
            ],
        ];
    }
};
