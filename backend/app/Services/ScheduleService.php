<?php

namespace App\Services;

use App\Models\CollectionPoint;
use Carbon\CarbonImmutable;
use Illuminate\Support\Collection;
use Illuminate\Validation\ValidationException;

/**
 * Horários de funcionamento: validação (sem sobreposição no mesmo dia, fim
 * depois do início, sem passar da meia-noite) e cálculo de "Aberto/Fechado".
 */
class ScheduleService
{
    private const WEEKDAYS = ['domingo', 'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado'];

    /**
     * @param  list<array{weekday: int|string, opens_at: string, closes_at: string}>  $intervals
     * @return list<array{weekday: int, opens_at: string, closes_at: string}>
     */
    public function normalize(array $intervals, string $field = 'schedules'): array
    {
        $normalized = [];
        foreach (array_values($intervals) as $i => $interval) {
            $weekday = (int) $interval['weekday'];
            $opens = $this->time($interval['opens_at']);
            $closes = $this->time($interval['closes_at']);

            if ($weekday < 0 || $weekday > 6) {
                throw ValidationException::withMessages(["{$field}.{$i}.weekday" => 'Dia da semana inválido.']);
            }
            if ($opens === null || $closes === null) {
                throw ValidationException::withMessages(["{$field}.{$i}" => 'Use o formato HH:MM.']);
            }
            if ($closes <= $opens) {
                throw ValidationException::withMessages(["{$field}.{$i}.closes_at" => 'O fechamento precisa ser depois da abertura (intervalos que passam da meia-noite não são aceitos).']);
            }
            $normalized[] = ['weekday' => $weekday, 'opens_at' => $opens, 'closes_at' => $closes];
        }

        usort($normalized, fn ($a, $b) => [$a['weekday'], $a['opens_at']] <=> [$b['weekday'], $b['opens_at']]);

        for ($i = 1; $i < count($normalized); $i++) {
            $prev = $normalized[$i - 1];
            $curr = $normalized[$i];
            if ($prev['weekday'] === $curr['weekday'] && $curr['opens_at'] < $prev['closes_at']) {
                $day = self::WEEKDAYS[$curr['weekday']];
                throw ValidationException::withMessages([$field => "Os horários de {$day} se sobrepõem."]);
            }
        }

        return $normalized;
    }

    public function replace(CollectionPoint $point, array $normalized): void
    {
        $point->schedules()->delete();
        foreach ($normalized as $interval) {
            $point->schedules()->create($interval);
        }
        $point->unsetRelation('schedules');
    }

    /**
     * Situação calculada no fuso de exibição (America/Sao_Paulo).
     *
     * @return array{state: string, label: string, closes_at: ?string, next_opens_at: ?string}
     */
    public function openingStatus(Collection $schedules, ?CarbonImmutable $now = null): array
    {
        if ($schedules->isEmpty()) {
            return ['state' => 'unknown', 'label' => 'Horário não informado', 'closes_at' => null, 'next_opens_at' => null];
        }

        $now = ($now ?? CarbonImmutable::now())->setTimezone(config('ecomap.display_timezone'));
        $time = $now->format('H:i:s');
        $today = (int) $now->dayOfWeek;

        $todayIntervals = $schedules->where('weekday', $today)->sortBy('opens_at');
        foreach ($todayIntervals as $interval) {
            if ($time >= $interval->opens_at && $time < $interval->closes_at) {
                $closes = substr($interval->closes_at, 0, 5);

                return ['state' => 'open', 'label' => "Aberto · Fecha às {$closes}", 'closes_at' => $closes, 'next_opens_at' => null];
            }
        }

        foreach ($todayIntervals as $interval) {
            if ($time < $interval->opens_at) {
                $opens = substr($interval->opens_at, 0, 5);

                return ['state' => 'closed', 'label' => "Fechado · Abre às {$opens}", 'closes_at' => null, 'next_opens_at' => $opens];
            }
        }

        for ($offset = 1; $offset <= 7; $offset++) {
            $day = ($today + $offset) % 7;
            $first = $schedules->where('weekday', $day)->sortBy('opens_at')->first();
            if ($first) {
                $opens = substr($first->opens_at, 0, 5);
                $when = $offset === 1 ? 'amanhã' : self::WEEKDAYS[$day];

                return ['state' => 'closed', 'label' => "Fechado · Abre {$when} às {$opens}", 'closes_at' => null, 'next_opens_at' => $opens];
            }
        }

        return ['state' => 'closed', 'label' => 'Fechado', 'closes_at' => null, 'next_opens_at' => null];
    }

    private function time(mixed $value): ?string
    {
        if (! is_string($value) || ! preg_match('/^([01]\d|2[0-3]):([0-5]\d)(:00)?$/', $value, $m)) {
            return null;
        }

        return "{$m[1]}:{$m[2]}:00";
    }
}
