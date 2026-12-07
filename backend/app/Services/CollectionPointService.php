<?php

namespace App\Services;

use App\Enums\CollectionPointStatus;
use App\Enums\RejectionReason;
use App\Exceptions\BusinessRuleException;
use App\Models\CollectionPoint;
use App\Models\User;
use App\Models\WasteCategory;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

/**
 * Regras dos pontos de coleta: cadastro, sugestão, máquina de estados,
 * aprovação com controle de concorrência, recusa, duplicidade e consultas.
 */
class CollectionPointService
{
    /** Campos de dados do ponto (sem status nem autoria). */
    public const DATA_FIELDS = [
        'name', 'description', 'point_type', 'phone', 'email', 'website',
        'street', 'number', 'complement', 'neighborhood', 'city', 'state', 'postal_code',
        'latitude', 'longitude', 'google_place_id',
    ];

    public function __construct(
        private readonly ScheduleService $schedules,
        private readonly SettingsService $settings,
        private readonly AdminActivityLogger $audit,
    ) {}

    // ------------------------------------------------------------------
    // Consultas públicas
    // ------------------------------------------------------------------

    /**
     * Pontos ativos para o mapa: bounding box ou posição + raio, categoria e
     * busca por nome; ordenados pela distância ao centro.
     *
     * @param  array{category?: ?string, lat?: ?float, lng?: ?float, radius?: ?int, bbox?: ?array, search?: ?string}  $filters
     */
    public function searchActive(array $filters): Collection
    {
        $query = CollectionPoint::query()
            ->select('collection_points.*')
            ->active()
            ->with(['wasteCategories' => fn ($q) => $q->active()->ordered()]);

        if (! empty($filters['bbox'])) {
            [$south, $west, $north, $east] = $filters['bbox'];
            GeoQuery::withinBox($query, $south, $west, $north, $east);
            $centerLat = ($south + $north) / 2;
            $centerLng = ($west + $east) / 2;
        } else {
            $centerLat = (float) $filters['lat'];
            $centerLng = (float) $filters['lng'];
            $radius = (int) ($filters['radius'] ?? $this->settings->int('map.default_search_radius_m'));
            GeoQuery::withinRadius($query, $centerLat, $centerLng, $radius);
        }

        if (! empty($filters['category'])) {
            $category = $filters['category'];
            $query->whereHas('wasteCategories', fn (Builder $q) => $q->active()
                ->where(fn ($w) => $w->where('waste_categories.uuid', $category)->orWhere('waste_categories.slug', $category)));
        } else {
            $query->whereHas('wasteCategories', fn (Builder $q) => $q->active());
        }

        if (! empty($filters['search'])) {
            $query->where('collection_points.name', 'like', '%'.$this->escapeLike($filters['search']).'%');
        }

        GeoQuery::selectDistance($query, $centerLat, $centerLng);
        GeoQuery::orderByDistance($query, $centerLat, $centerLng);

        return $query->limit($this->settings->int('map.max_points_per_query'))->get();
    }

    // ------------------------------------------------------------------
    // Cadastro, sugestão e edição
    // ------------------------------------------------------------------

    /**
     * Sugestão de cidadão: entra como pendente. Exige e-mail verificado e
     * respeita o limite diário de app_settings.
     *
     * @param  array<string, mixed>  $data
     */
    public function suggest(User $user, array $data): CollectionPoint
    {
        if (! $user->hasVerifiedEmail()) {
            throw new BusinessRuleException('Confirme seu e-mail para sugerir pontos de coleta.', 'email_not_verified', 403);
        }

        $limit = $this->settings->int('points.max_suggestions_per_day');

        return DB::transaction(function () use ($user, $data, $limit) {
            // Trava a linha do usuário: envios simultâneos esperam a vez e
            // contam as sugestões já gravadas, sem estourar o limite.
            User::query()->whereKey($user->id)->lockForUpdate()->first();

            $today = CollectionPoint::withTrashed()
                ->where('submitted_by_user_id', $user->id)
                ->where('created_at', '>=', now()->subDay())
                ->count();

            if ($today >= $limit) {
                throw new BusinessRuleException('Você já enviou o máximo de sugestões por hoje. Tente amanhã.', 'daily_suggestion_limit', 429);
            }

            $point = new CollectionPoint($this->onlyData($data));
            $point->status = CollectionPointStatus::Pending;
            $point->submitted_by_user_id = $user->id;
            $point->save();

            $this->syncCategories($point, $data['categories'] ?? [], onlyActive: true);
            $this->schedules->replace($point, $this->schedules->normalize($data['schedules'] ?? []));

            return $point->load(['wasteCategories', 'schedules']);
        });
    }

    /**
     * Cadastro direto pela área administrativa: entra como ativo.
     *
     * @param  array<string, mixed>  $data
     */
    public function create(User $admin, array $data): CollectionPoint
    {
        $point = DB::transaction(function () use ($admin, $data) {
            $point = new CollectionPoint($this->onlyData($data));
            $point->status = CollectionPointStatus::Active;
            $point->created_by_user_id = $admin->id;
            $point->updated_by_user_id = $admin->id;
            $point->save();

            $this->syncCategories($point, $data['categories'] ?? []);
            $this->schedules->replace($point, $this->schedules->normalize($data['schedules'] ?? []));

            return $point->load(['wasteCategories', 'schedules']);
        });

        $this->audit->log($admin, 'collection_point.created', $point, $this->snapshot($point));

        return $point;
    }

    /**
     * @param  array<string, mixed>  $data
     */
    public function update(User $admin, CollectionPoint $point, array $data): CollectionPoint
    {
        $before = $this->snapshot($point->load(['wasteCategories', 'schedules']));

        DB::transaction(function () use ($admin, $point, $data) {
            $point->fill($this->onlyData($data));
            $point->updated_by_user_id = $admin->id;
            $point->save();

            if (array_key_exists('categories', $data)) {
                $this->syncCategories($point, $data['categories']);
            }
            if (array_key_exists('schedules', $data)) {
                $this->schedules->replace($point, $this->schedules->normalize($data['schedules'] ?? []));
            }
        });

        $point->load(['wasteCategories', 'schedules']);
        $this->audit->log($admin, 'collection_point.updated', $point, AdminActivityLogger::diff($before, $this->snapshot($point)));

        return $point;
    }

    public function delete(User $admin, CollectionPoint $point): void
    {
        $this->audit->log($admin, 'collection_point.deleted', $point, ['name' => $point->name, 'status' => $point->status->value]);
        $point->delete();
    }

    // ------------------------------------------------------------------
    // Avaliação (máquina de estados)
    // ------------------------------------------------------------------

    /**
     * Aprova a sugestão, com ou sem correções. Bloqueia a linha para evitar
     * que dois administradores avaliem a mesma sugestão ao mesmo tempo.
     *
     * @param  array<string, mixed>  $corrections
     */
    public function approve(User $admin, CollectionPoint $point, array $corrections = []): CollectionPoint
    {
        return DB::transaction(function () use ($admin, $point, $corrections) {
            $locked = $this->lockPending($point);
            if ($locked->submitted_by_user_id === $admin->id) {
                throw new BusinessRuleException('Você não pode aprovar a própria sugestão. Peça para outro administrador avaliar.', 'own_suggestion', 403);
            }
            $before = $this->snapshot($locked->load(['wasteCategories', 'schedules']));

            $locked->fill($this->onlyData($corrections));
            if (array_key_exists('categories', $corrections)) {
                $this->syncCategories($locked, $corrections['categories']);
            }
            if (array_key_exists('schedules', $corrections)) {
                $this->schedules->replace($locked, $this->schedules->normalize($corrections['schedules'] ?? []));
            }
            if ($locked->wasteCategories()->count() === 0) {
                throw ValidationException::withMessages(['categories' => 'Escolha ao menos uma categoria aceita.']);
            }

            $locked->status = CollectionPointStatus::Active;
            $locked->updated_by_user_id = $admin->id;
            $locked->reviewed_by_user_id = $admin->id;
            $locked->reviewed_at = now();
            $locked->save();

            $locked->reviews()->create([
                'reviewer_user_id' => $admin->id,
                'previous_status' => CollectionPointStatus::Pending,
                'new_status' => CollectionPointStatus::Active,
            ]);

            $locked->load(['wasteCategories', 'schedules']);
            $corrected = AdminActivityLogger::diff($before, $this->snapshot($locked));
            unset($corrected['status']);

            $this->audit->log($admin, 'collection_point.approved', $locked, [
                'status' => ['old' => 'pending', 'new' => 'active'],
                'corrections' => $corrected,
            ]);

            return $locked;
        });
    }

    public function reject(User $admin, CollectionPoint $point, RejectionReason $reason, string $comment, ?CollectionPoint $duplicateOf = null): CollectionPoint
    {
        if ($reason === RejectionReason::Duplicate && ! $duplicateOf) {
            throw ValidationException::withMessages(['duplicate_of' => 'Informe o ponto já existente.']);
        }
        if ($duplicateOf && $duplicateOf->is($point)) {
            throw ValidationException::withMessages(['duplicate_of' => 'Escolha um ponto diferente da sugestão.']);
        }
        if (trim($comment) === '') {
            throw ValidationException::withMessages(['comment' => 'Escreva a explicação para o cidadão.']);
        }

        return DB::transaction(function () use ($admin, $point, $reason, $comment, $duplicateOf) {
            $locked = $this->lockPending($point);

            $locked->status = CollectionPointStatus::Rejected;
            $locked->reviewed_by_user_id = $admin->id;
            $locked->reviewed_at = now();
            $locked->save();

            $locked->reviews()->create([
                'reviewer_user_id' => $admin->id,
                'previous_status' => CollectionPointStatus::Pending,
                'new_status' => CollectionPointStatus::Rejected,
                'reason_code' => $reason,
                'duplicate_of_collection_point_id' => $duplicateOf?->id,
                'comment' => trim($comment),
            ]);

            $this->audit->log($admin, 'collection_point.rejected', $locked, [
                'status' => ['old' => 'pending', 'new' => 'rejected'],
                'reason_code' => $reason->value,
                'duplicate_of' => $duplicateOf?->uuid,
                'comment' => trim($comment),
            ]);

            return $locked;
        });
    }

    public function activate(User $admin, CollectionPoint $point): CollectionPoint
    {
        return $this->transition($admin, $point, CollectionPointStatus::Active, 'collection_point.activated');
    }

    public function deactivate(User $admin, CollectionPoint $point): CollectionPoint
    {
        return $this->transition($admin, $point, CollectionPointStatus::Inactive, 'collection_point.deactivated');
    }

    private function transition(User $admin, CollectionPoint $point, CollectionPointStatus $target, string $action): CollectionPoint
    {
        return DB::transaction(function () use ($admin, $point, $target, $action) {
            /** @var CollectionPoint $locked */
            $locked = CollectionPoint::query()->whereKey($point->id)->lockForUpdate()->firstOrFail();
            $from = $locked->status;

            if ($from === CollectionPointStatus::Pending) {
                throw new BusinessRuleException('Sugestões pendentes são avaliadas na tela de Aprovações.', 'invalid_transition', 409);
            }
            if (! $from->canTransitionTo($target)) {
                throw new BusinessRuleException("Não é possível passar de \"{$from->label()}\" para \"{$target->label()}\".", 'invalid_transition', 409);
            }

            $locked->status = $target;
            $locked->updated_by_user_id = $admin->id;
            $locked->reviewed_by_user_id = $admin->id;
            $locked->reviewed_at = now();
            $locked->save();

            $locked->reviews()->create([
                'reviewer_user_id' => $admin->id,
                'previous_status' => $from,
                'new_status' => $target,
            ]);

            $this->audit->log($admin, $action, $locked, ['status' => ['old' => $from->value, 'new' => $target->value]]);

            return $locked;
        });
    }

    /** Trava a linha e confirma que a sugestão ainda está pendente. */
    private function lockPending(CollectionPoint $point): CollectionPoint
    {
        /** @var CollectionPoint $locked */
        $locked = CollectionPoint::query()->whereKey($point->id)->lockForUpdate()->firstOrFail();

        if ($locked->status !== CollectionPointStatus::Pending) {
            $review = $locked->reviews()->with('reviewer')->latest('created_at')->latest('id')->first();
            $who = $review?->reviewer?->name ?? 'outro administrador';
            $when = ($review?->created_at ?? $locked->reviewed_at ?? now())
                ->setTimezone(config('ecomap.display_timezone'))->format('H:i');

            throw new BusinessRuleException(
                "Esta sugestão já foi avaliada por {$who} às {$when}.",
                'already_reviewed', 409,
            );
        }

        return $locked;
    }

    // ------------------------------------------------------------------
    // Duplicidade
    // ------------------------------------------------------------------

    /** Pontos num raio de 200 m (sem filtro de status), exceto o próprio. */
    public function nearby(CollectionPoint $point, ?int $radius = null): Collection
    {
        $radius ??= config('ecomap.points.duplicate_radius_m');
        $query = CollectionPoint::query()
            ->select('collection_points.*')
            ->whereKeyNot($point->id)
            ->with('wasteCategories');

        GeoQuery::withinRadius($query, $point->latitude, $point->longitude, $radius);
        GeoQuery::selectDistance($query, $point->latitude, $point->longitude);
        GeoQuery::orderByDistance($query, $point->latitude, $point->longitude);

        return $query->limit(50)->get();
    }

    /** Adiciona a coluna possible_duplicate (ponto ativo a até 100 m). */
    public static function withPossibleDuplicate(Builder $query): Builder
    {
        $radius = (int) config('ecomap.points.duplicate_badge_radius_m');
        $deg = $radius / 111320 * 2;

        return $query->selectRaw(
            'EXISTS (SELECT 1 FROM collection_points AS other
                WHERE other.id <> collection_points.id
                  AND other.deleted_at IS NULL
                  AND other.status = ?
                  AND other.latitude BETWEEN collection_points.latitude - ? AND collection_points.latitude + ?
                  AND other.longitude BETWEEN collection_points.longitude - ? AND collection_points.longitude + ?
                  AND ST_Distance_Sphere(POINT(other.longitude, other.latitude), POINT(collection_points.longitude, collection_points.latitude)) <= ?) AS possible_duplicate',
            [CollectionPointStatus::Active->value, $deg, $deg, $deg, $deg, $radius],
        );
    }

    // ------------------------------------------------------------------
    // Apoio
    // ------------------------------------------------------------------

    /**
     * @param  list<array{uuid: string, conditions?: ?string}>  $categories
     */
    private function syncCategories(CollectionPoint $point, array $categories, bool $onlyActive = false): void
    {
        $uuids = array_values(array_unique(array_column($categories, 'uuid')));
        $found = WasteCategory::query()
            ->whereIn('uuid', $uuids)
            ->when($onlyActive, fn ($q) => $q->active())
            ->pluck('id', 'uuid');

        if (count($uuids) === 0) {
            throw ValidationException::withMessages(['categories' => 'Escolha ao menos uma categoria aceita.']);
        }
        if ($found->count() !== count($uuids)) {
            throw ValidationException::withMessages(['categories' => 'Uma das categorias escolhidas não está disponível.']);
        }

        $sync = [];
        foreach ($categories as $item) {
            $conditions = isset($item['conditions']) ? trim((string) $item['conditions']) : null;
            $sync[$found[$item['uuid']]] = ['conditions' => $conditions !== '' ? $conditions : null, 'created_at' => now()];
        }

        $point->wasteCategories()->sync($sync);
        $point->unsetRelation('wasteCategories');
    }

    /**
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     */
    private function onlyData(array $data): array
    {
        $values = array_intersect_key($data, array_flip(self::DATA_FIELDS));

        if (isset($values['state'])) {
            $values['state'] = mb_strtoupper($values['state']);
        }
        if (array_key_exists('postal_code', $values)) {
            $digits = preg_replace('/\D/', '', (string) $values['postal_code']);
            $values['postal_code'] = $digits !== '' ? $digits : null;
        }
        foreach (['description', 'phone', 'email', 'website', 'number', 'complement', 'neighborhood', 'google_place_id'] as $nullable) {
            if (array_key_exists($nullable, $values) && is_string($values[$nullable]) && trim($values[$nullable]) === '') {
                $values[$nullable] = null;
            }
        }

        return $values;
    }

    /** Estado do ponto para a auditoria e para a etiqueta "Corrigido". */
    public function snapshot(CollectionPoint $point): array
    {
        $data = [];
        foreach (self::DATA_FIELDS as $field) {
            $value = $point->getAttribute($field);
            $data[$field] = $value instanceof \BackedEnum ? $value->value : $value;
        }
        $data['status'] = $point->status?->value;
        $data['categories'] = $point->wasteCategories
            ->map(fn ($c) => ['uuid' => $c->uuid, 'conditions' => $c->pivot->conditions])
            ->sortBy('uuid')->values()->all();
        $data['schedules'] = $point->schedules
            ->map(fn ($s) => ['weekday' => $s->weekday, 'opens_at' => substr($s->opens_at, 0, 5), 'closes_at' => substr($s->closes_at, 0, 5)])
            ->values()->all();

        return $data;
    }

    private function escapeLike(string $value): string
    {
        return addcslashes($value, '%_\\');
    }
}
