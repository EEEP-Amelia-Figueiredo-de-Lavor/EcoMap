<?php

namespace Tests\Unit;

use App\Models\CollectionPointSchedule;
use App\Services\ScheduleService;
use Carbon\CarbonImmutable;
use Illuminate\Validation\ValidationException;
use Tests\TestCase;

class ScheduleServiceTest extends TestCase
{
    protected bool $seed = false;

    private function schedules(array $rows)
    {
        return collect($rows)->map(fn ($r) => new CollectionPointSchedule(['weekday' => $r[0], 'opens_at' => $r[1].':00', 'closes_at' => $r[2].':00']));
    }

    public function test_aceita_turno_duplo_e_recusa_sobreposicao(): void
    {
        $service = new ScheduleService;
        $ok = $service->normalize([
            ['weekday' => 1, 'opens_at' => '14:00', 'closes_at' => '18:00'],
            ['weekday' => 1, 'opens_at' => '08:00', 'closes_at' => '12:00'],
        ]);
        $this->assertSame('08:00:00', $ok[0]['opens_at']);

        $this->expectException(ValidationException::class);
        $service->normalize([
            ['weekday' => 1, 'opens_at' => '08:00', 'closes_at' => '12:00'],
            ['weekday' => 1, 'opens_at' => '11:00', 'closes_at' => '18:00'],
        ]);
    }

    public function test_recusa_fechamento_antes_da_abertura(): void
    {
        $this->expectException(ValidationException::class);
        (new ScheduleService)->normalize([['weekday' => 2, 'opens_at' => '22:00', 'closes_at' => '02:00']]);
    }

    public function test_situacao_aberto_fechado_e_nao_informado(): void
    {
        $service = new ScheduleService;
        $rows = $this->schedules([[1, '08:00', '12:00'], [1, '14:00', '18:00']]);

        // Segunda-feira, 10:00 em São Paulo (13:00 UTC).
        $monday10 = CarbonImmutable::parse('2026-12-07 13:00:00', 'UTC');
        $this->assertSame('Aberto · Fecha às 12:00', $service->openingStatus($rows, $monday10)['label']);

        $monday13 = CarbonImmutable::parse('2026-12-07 16:00:00', 'UTC');
        $status = $service->openingStatus($rows, $monday13);
        $this->assertSame('closed', $status['state']);
        $this->assertSame('Fechado · Abre às 14:00', $status['label']);

        $this->assertSame('Horário não informado', $service->openingStatus(collect())['label']);
    }
}
