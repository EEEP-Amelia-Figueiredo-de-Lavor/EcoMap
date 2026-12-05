<?php

namespace Tests\Unit;

use App\Support\Cpf;
use App\Support\Mask;
use PHPUnit\Framework\TestCase;

class CpfTest extends TestCase
{
    public function test_valida_pelos_digitos_verificadores(): void
    {
        $this->assertTrue(Cpf::isValid('529.982.247-25'));
        $this->assertTrue(Cpf::isValid('52998224725'));
        $this->assertFalse(Cpf::isValid('529.982.247-24'));
        $this->assertFalse(Cpf::isValid('111.111.111-11'));
        $this->assertFalse(Cpf::isValid('123'));
    }

    public function test_mascara_e_formato(): void
    {
        $this->assertSame('***.982.247-**', Cpf::mask('52998224725'));
        $this->assertTrue(Cpf::looksLikeCpf('529.982.247-25'));
        $this->assertTrue(Cpf::looksLikeCpf('52998224725'));
        $this->assertFalse(Cpf::looksLikeCpf('fulano@example.com'));
    }

    public function test_mascara_de_email(): void
    {
        $this->assertSame('fu***@gmail.com', Mask::email('fulano@gmail.com'));
        $this->assertSame('a***@example.com', Mask::email('a@example.com'));
    }
}
