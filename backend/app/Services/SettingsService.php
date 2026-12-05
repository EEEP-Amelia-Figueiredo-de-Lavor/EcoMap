<?php

namespace App\Services;

use App\Enums\LegalDocument;
use App\Models\AppSetting;
use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Validation\ValidationException;

/**
 * Configurações gerais (tabela app_settings). Cada chave tem tipo, grupo,
 * rótulo e valor padrão definidos aqui; o banco guarda o valor atual.
 */
class SettingsService
{
    private const CACHE_KEY = 'app_settings.all';

    /**
     * @return array<string, array{group: string, label: string, type: string, default: mixed, min?: int, max?: int}>
     */
    public static function definitions(): array
    {
        return [
            'points.max_suggestions_per_day' => [
                'group' => 'points', 'label' => 'Limite diário de sugestões por usuário', 'type' => 'int', 'default' => 5, 'min' => 1, 'max' => 100,
            ],
            'map.default_search_radius_m' => [
                'group' => 'map', 'label' => 'Raio padrão de busca do mapa (metros)', 'type' => 'int', 'default' => 5000, 'min' => 100, 'max' => 50000,
            ],
            'map.max_points_per_query' => [
                'group' => 'map', 'label' => 'Máximo de pontos por consulta do mapa', 'type' => 'int', 'default' => 200, 'min' => 10, 'max' => 500,
            ],
            'retention.admin_logs_years' => [
                'group' => 'retention', 'label' => 'Retenção do histórico administrativo (anos)', 'type' => 'int', 'default' => 5, 'min' => 1, 'max' => 20,
            ],
            'retention.admin_logs_ip_months' => [
                'group' => 'retention', 'label' => 'Anonimização de IP e aparelho no histórico (meses)', 'type' => 'int', 'default' => 12, 'min' => 6, 'max' => 60,
            ],
            'retention.consents_years_after_deletion' => [
                'group' => 'retention', 'label' => 'Retenção dos consentimentos após a exclusão da conta (anos)', 'type' => 'int', 'default' => 5, 'min' => 1, 'max' => 20,
            ],
            'retention.verification_codes_days' => [
                'group' => 'retention', 'label' => 'Remoção de códigos de verificação usados ou expirados (dias)', 'type' => 'int', 'default' => 7, 'min' => 1, 'max' => 90,
            ],
            'legal.terms_of_use' => [
                'group' => 'legal', 'label' => 'Termos de uso', 'type' => 'legal', 'default' => ['version' => '0.1', 'body' => ''],
            ],
            'legal.privacy_policy' => [
                'group' => 'legal', 'label' => 'Política de privacidade', 'type' => 'legal', 'default' => ['version' => '0.1', 'body' => ''],
            ],
        ];
    }

    /** @return array<string, mixed> */
    public function all(): array
    {
        $stored = Cache::remember(self::CACHE_KEY, 300, fn () => AppSetting::query()->pluck('value', 'setting_key')->all());

        $values = [];
        foreach (self::definitions() as $key => $definition) {
            $values[$key] = array_key_exists($key, $stored) ? $stored[$key] : $definition['default'];
        }

        return $values;
    }

    public function get(string $key): mixed
    {
        return $this->all()[$key] ?? null;
    }

    public function int(string $key): int
    {
        return (int) $this->get($key);
    }

    /** @return array{version: string, body: string} */
    public function legal(LegalDocument $document): array
    {
        $value = (array) $this->get($document->settingKey());

        return ['version' => (string) ($value['version'] ?? ''), 'body' => (string) ($value['body'] ?? '')];
    }

    /**
     * Atualiza as chaves informadas e devolve o antes/depois para a auditoria.
     *
     * @param  array<string, mixed>  $values
     * @return array<string, array{old: mixed, new: mixed}>
     */
    public function update(array $values, ?User $by): array
    {
        $definitions = self::definitions();
        $current = $this->all();
        $changes = [];

        foreach ($values as $key => $value) {
            if (! isset($definitions[$key])) {
                throw ValidationException::withMessages([$key => 'Configuração desconhecida.']);
            }
            $value = $this->cast($key, $value, $definitions[$key]);
            if ($current[$key] === $value) {
                continue;
            }

            AppSetting::query()->updateOrCreate(
                ['setting_key' => $key],
                ['value' => $value, 'group' => $definitions[$key]['group'], 'updated_by_user_id' => $by?->id],
            );
            $changes[$key] = ['old' => $current[$key], 'new' => $value];
        }

        Cache::forget(self::CACHE_KEY);

        return $changes;
    }

    /** @param array<string, mixed> $definition */
    private function cast(string $key, mixed $value, array $definition): mixed
    {
        if ($definition['type'] === 'int') {
            if (! is_numeric($value) || (int) $value != $value || $value < $definition['min'] || $value > $definition['max']) {
                throw ValidationException::withMessages([
                    $key => "Informe um número inteiro entre {$definition['min']} e {$definition['max']}.",
                ]);
            }

            return (int) $value;
        }

        if (! is_array($value) || ! is_string($value['version'] ?? null) || ! is_string($value['body'] ?? null)
            || trim($value['version']) === '' || mb_strlen($value['version']) > 20 || trim($value['body']) === '') {
            throw ValidationException::withMessages([
                $key => 'Informe a versão (até 20 caracteres) e o texto do documento.',
            ]);
        }

        return ['version' => trim($value['version']), 'body' => $value['body']];
    }

    public function flush(): void
    {
        Cache::forget(self::CACHE_KEY);
    }
}
