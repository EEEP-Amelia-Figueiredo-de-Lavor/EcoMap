<?php

namespace Tests\Feature\Admin;

use App\Enums\CollectionPointStatus;
use App\Models\AdminActivityLog;
use App\Models\CollectionPoint;
use App\Models\CollectionPointReview;
use App\Models\User;
use App\Models\WasteCategory;
use App\Services\CollectionPointService;
use App\Support\Cpf;
use Tests\TestCase;

class ApprovalTest extends TestCase
{
    private WasteCategory $papel;

    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();
        $this->papel = WasteCategory::query()->where('slug', 'papel')->firstOrFail();
        $this->admin = $this->admin();
        $this->admin->forceFill(['name' => 'Fulano Admin'])->save();
        $this->loginAs($this->admin);
    }

    public function test_fila_de_pendentes_mais_antigas_primeiro_com_possivel_duplicado(): void
    {
        $older = CollectionPoint::factory()->pending()->accepting($this->papel)->at(-6.3600, -39.3000)->create(['created_at' => now()->subDays(3)]);
        $newer = CollectionPoint::factory()->pending()->accepting($this->papel)->at(-5.0, -40.0)->create(['created_at' => now()->subDay()]);
        CollectionPoint::factory()->accepting($this->papel)->at(-6.3603, -39.3003)->create(); // ativo a ~45 m

        $list = $this->api('GET', 'admin/collection-points?status=pending')->assertOk();
        $this->assertSame([$older->uuid, $newer->uuid], array_column($list->json('data'), 'uuid'));
        $this->assertTrue($list->json('data.0.possible_duplicate'));
        $this->assertFalse($list->json('data.1.possible_duplicate'));

        $this->api('GET', 'admin/collection-points?status=pending&possible_duplicate=1')->assertOk()->assertJsonCount(1, 'data');
    }

    public function test_revisao_mostra_pontos_proximos_e_quem_sugeriu_sem_cpf(): void
    {
        $citizen = User::factory()->create(['email' => 'fulano@gmail.com']);
        $citizen->forceFill(['cpf_encrypted' => '52998224725', 'cpf_hash' => Cpf::hash('52998224725')])->save();
        $suggestion = CollectionPoint::factory()->pending($citizen)->accepting($this->papel)->at(-6.3600, -39.3000)->create();
        $near = CollectionPoint::factory()->accepting($this->papel)->at(-6.3603, -39.3003)->create();
        CollectionPoint::factory()->accepting($this->papel)->at(-6.3700, -39.3100)->create();

        $this->api('GET', "admin/collection-points/{$suggestion->uuid}")->assertOk()
            ->assertJsonPath('data.submitted_by.email_masked', 'fu***@gmail.com')
            ->assertJsonPath('data.submitted_by.suggestions.total', 1)
            ->assertJsonMissingPath('data.submitted_by.cpf_masked');

        $nearby = $this->api('GET', "admin/collection-points/{$suggestion->uuid}/nearby")->assertOk();
        $this->assertSame([$near->uuid], array_column($nearby->json('data'), 'uuid'));
        $this->assertLessThan(200, $nearby->json('data.0.distance_m'));
    }

    public function test_aprovar_com_correcoes_publica_e_registra(): void
    {
        $suggestion = CollectionPoint::factory()->pending()->accepting($this->papel)->create(['name' => '[EXEMPLO] Nome errado']);
        $vidro = WasteCategory::query()->where('slug', 'vidro')->firstOrFail();

        $response = $this->api('POST', "admin/collection-points/{$suggestion->uuid}/approve", [
            'name' => '[EXEMPLO] Nome corrigido',
            'latitude' => -6.3611,
            'categories' => [['uuid' => $this->papel->uuid], ['uuid' => $vidro->uuid, 'conditions' => 'Só garrafas']],
        ])->assertOk()->assertJsonPath('data.status.value', 'active')->assertJsonPath('next', null);

        $point = $suggestion->fresh();
        $this->assertSame(CollectionPointStatus::Active, $point->status);
        $this->assertSame('[EXEMPLO] Nome corrigido', $point->name);
        $this->assertSame($this->admin->id, $point->reviewed_by_user_id);
        $this->assertCount(2, $point->wasteCategories);

        $review = CollectionPointReview::query()->where('collection_point_id', $point->id)->firstOrFail();
        $this->assertSame(CollectionPointStatus::Pending, $review->previous_status);
        $log = AdminActivityLog::query()->where('action', 'collection_point.approved')->firstOrFail();
        $this->assertSame('[EXEMPLO] Nome errado', $log->changes['corrections']['name']['old']);
        $this->assertSame($this->admin->email, $log->user_email_snapshot);

        // Agora aparece no mapa público.
        $this->logoutClient()->api('GET', 'collection-points?bbox=-6.40,-39.35,-6.30,-39.25&category=vidro')->assertOk()->assertJsonCount(1, 'data');
        $this->assertNotEmpty($response->json('message'));
    }

    public function test_recusar_exige_motivo_e_explicacao_e_cidadao_ve(): void
    {
        $citizen = User::factory()->create();
        $suggestion = CollectionPoint::factory()->pending($citizen)->accepting($this->papel)->create();
        $next = CollectionPoint::factory()->pending()->accepting($this->papel)->create(['created_at' => now()->addMinute()]);

        $this->api('POST', "admin/collection-points/{$suggestion->uuid}/reject", ['reason_code' => 'not_found'])
            ->assertUnprocessable()->assertJsonValidationErrors('comment');

        $this->api('POST', "admin/collection-points/{$suggestion->uuid}/reject", [
            'reason_code' => 'not_found', 'comment' => 'Não encontramos este local no endereço informado.',
        ])->assertOk()->assertJsonPath('data.status.value', 'rejected')->assertJsonPath('next.uuid', $next->uuid);

        $this->loginAs($citizen)->api('GET', 'me/collection-point-suggestions')
            ->assertJsonPath('data.0.rejection.comment', 'Não encontramos este local no endereço informado.');
    }

    public function test_marcar_como_duplicado(): void
    {
        $existing = CollectionPoint::factory()->accepting($this->papel)->create();
        $suggestion = CollectionPoint::factory()->pending()->accepting($this->papel)->create();

        $this->api('POST', "admin/collection-points/{$suggestion->uuid}/reject", ['reason_code' => 'duplicate', 'comment' => 'Este local já está no mapa.'])
            ->assertUnprocessable()->assertJsonValidationErrors('duplicate_of');

        $this->api('POST', "admin/collection-points/{$suggestion->uuid}/reject", [
            'reason_code' => 'duplicate', 'comment' => 'Este local já está no mapa.', 'duplicate_of' => $existing->uuid,
        ])->assertOk();

        $this->assertSame($existing->id, CollectionPointReview::query()->latest('id')->first()->duplicate_of_collection_point_id);
    }

    public function test_administrador_nao_aprova_a_propria_sugestao(): void
    {
        $suggestion = CollectionPoint::factory()->pending($this->admin)->accepting($this->papel)->create();

        $this->api('POST', "admin/collection-points/{$suggestion->uuid}/approve")
            ->assertStatus(403)->assertJsonPath('code', 'own_suggestion');
        $this->assertSame(CollectionPointStatus::Pending, $suggestion->fresh()->status);

        $this->loginAs($this->admin())->api('POST', "admin/collection-points/{$suggestion->uuid}/approve")->assertOk();
    }

    public function test_concorrencia_sugestao_ja_avaliada(): void
    {
        $suggestion = CollectionPoint::factory()->pending()->accepting($this->papel)->create();
        $other = $this->admin();
        $other->forceFill(['name' => 'Beltrana'])->save();
        app(CollectionPointService::class)->approve($other, $suggestion);

        $this->api('POST', "admin/collection-points/{$suggestion->uuid}/reject", ['reason_code' => 'other', 'comment' => 'Motivo qualquer.'])
            ->assertStatus(409)->assertJsonPath('code', 'already_reviewed')
            ->assertJsonPath('message', fn ($m) => str_starts_with($m, 'Esta sugestão já foi avaliada por Beltrana às '));
    }

    public function test_recusada_e_final_e_ativar_desativar(): void
    {
        $point = CollectionPoint::factory()->accepting($this->papel)->create();
        $this->api('POST', "admin/collection-points/{$point->uuid}/deactivate")->assertOk()->assertJsonPath('data.status.value', 'inactive');
        $this->api('POST', "admin/collection-points/{$point->uuid}/deactivate")->assertStatus(409);
        $this->api('POST', "admin/collection-points/{$point->uuid}/activate")->assertOk()->assertJsonPath('data.status.value', 'active');

        $rejected = CollectionPoint::factory()->status(CollectionPointStatus::Rejected)->create();
        $this->api('POST', "admin/collection-points/{$rejected->uuid}/activate")->assertStatus(409);
        $this->api('POST', "admin/collection-points/{$rejected->uuid}/approve")->assertStatus(409);
        $this->assertSame(2, CollectionPointReview::query()->where('collection_point_id', $point->id)->count());
    }

    public function test_cadastro_direto_entra_ativo_com_horarios(): void
    {
        $response = $this->api('POST', 'admin/collection-points', [
            'name' => '[EXEMPLO] Ecoponto', 'point_type' => 'ecoponto',
            'street' => 'Rua de Exemplo', 'city' => 'Cidade de Exemplo', 'state' => 'EX',
            'latitude' => -6.35, 'longitude' => -39.29,
            'categories' => [['uuid' => $this->papel->uuid]],
            'schedules' => [['weekday' => 6, 'opens_at' => '08:00', 'closes_at' => '12:00']],
        ])->assertCreated()->assertJsonPath('data.status.value', 'active')->assertJsonPath('data.is_suggestion', false);

        $uuid = $response->json('data.uuid');
        $this->api('PATCH', "admin/collection-points/{$uuid}", ['name' => '[EXEMPLO] Ecoponto Central'])->assertOk();
        $this->assertTrue(AdminActivityLog::query()->where('action', 'collection_point.updated')->exists());
        $this->api('DELETE', "admin/collection-points/{$uuid}")->assertOk();
        $this->assertSoftDeleted('collection_points', ['uuid' => $uuid]);
    }

    public function test_estatisticas_e_indicadores(): void
    {
        CollectionPoint::factory()->pending()->accepting($this->papel)->create();
        CollectionPoint::factory()->accepting($this->papel)->create();

        $this->api('GET', 'admin/dashboard')->assertOk()
            ->assertJsonPath('data.pending_suggestions', 1)
            ->assertJsonPath('data.active_points', 1);

        $stats = $this->api('GET', 'admin/statistics')->assertOk();
        $papel = collect($stats->json('data.points_by_category'))->firstWhere('uuid', $this->papel->uuid);
        $this->assertSame(1, $papel['active_points']);
        $this->assertSame(1, $stats->json('data.suggestions_last_30_days.received'));
    }
}
