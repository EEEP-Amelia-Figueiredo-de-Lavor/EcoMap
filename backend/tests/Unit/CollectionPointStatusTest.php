<?php

namespace Tests\Unit;

use App\Enums\CollectionPointStatus as S;
use App\Services\AdminActivityLogger;
use Illuminate\Http\Request;
use PHPUnit\Framework\TestCase;

class CollectionPointStatusTest extends TestCase
{
    public function test_maquina_de_estados(): void
    {
        $this->assertTrue(S::Pending->canTransitionTo(S::Active));
        $this->assertTrue(S::Pending->canTransitionTo(S::Rejected));
        $this->assertTrue(S::Active->canTransitionTo(S::Inactive));
        $this->assertTrue(S::Inactive->canTransitionTo(S::Active));
        $this->assertFalse(S::Rejected->canTransitionTo(S::Active));
        $this->assertFalse(S::Active->canTransitionTo(S::Pending));
    }

    public function test_auditoria_remove_campos_sensiveis(): void
    {
        $logger = new AdminActivityLogger(new Request);
        $clean = $logger->sanitize(['name' => 'A', 'password' => 'x', 'nested' => ['cpf' => '1', 'token' => 't', 'ok' => 1]]);
        $this->assertSame(['name' => 'A', 'nested' => ['ok' => 1]], $clean);
    }
}
