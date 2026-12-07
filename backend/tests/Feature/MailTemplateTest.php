<?php

namespace Tests\Feature;

use App\Enums\VerificationPurpose;
use App\Mail\SecurityNoticeMail;
use App\Mail\VerificationCodeMail;
use Tests\TestCase;

class MailTemplateTest extends TestCase
{
    public function test_emails_de_codigo_mostram_codigo_e_assinatura(): void
    {
        foreach (VerificationPurpose::cases() as $purpose) {
            $mail = new VerificationCodeMail($purpose, '482913', 'Maria', [
                ['device_name' => 'Celular Android', 'ip' => '10.0.0.1', 'user_agent' => null, 'at' => '2026-12-06T21:10:00Z'],
            ]);

            $mail->assertSeeInHtml('482913')
                ->assertSeeInHtml('Equipe de Suporte EcoTech')
                ->assertSeeInHtml('Olá, Maria!')
                ->assertSeeInText('482913');
            $this->assertSame('Suporte EcoTech · EcoMap', $mail->envelope()->from->name);
        }

        (new VerificationCodeMail(VerificationPurpose::AccountUnlock, '482913', 'Maria', [
            ['device_name' => 'Celular Android', 'ip' => '10.0.0.1', 'user_agent' => null, 'at' => '2026-12-06T21:10:00Z'],
        ]))->assertSeeInHtml('Celular Android')->assertSeeInHtml('06/12/2026 às 18:10');
    }

    public function test_alerta_de_seguranca_usa_o_mesmo_modelo(): void
    {
        (new SecurityNoticeMail('Novo acesso', 'João', ['Primeiro parágrafo.'], 'Aviso importante.'))
            ->assertSeeInHtml('Olá, João!')
            ->assertSeeInHtml('Aviso importante.')
            ->assertSeeInText('Equipe de Suporte EcoTech');
    }
}
