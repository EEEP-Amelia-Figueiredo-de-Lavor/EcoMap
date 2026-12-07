<?php

namespace App\Mail;

use App\Enums\VerificationPurpose;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Address;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;
use Illuminate\Support\Carbon;

/** Código de 6 dígitos: confirmar e-mail, redefinir senha ou desbloquear a conta. */
class VerificationCodeMail extends Mailable implements ShouldQueue
{
    use Queueable, SerializesModels;

    /**
     * @param  list<array{device_name: ?string, ip: string, user_agent?: ?string, at: string}>  $attempts  Tentativas que bloquearam a conta (só no desbloqueio).
     */
    public function __construct(
        public readonly VerificationPurpose $purpose,
        public readonly string $code,
        public readonly string $userName,
        public readonly array $attempts = [],
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(
            from: new Address((string) config('mail.from.address'), (string) config('ecomap.mail.from_name')),
            subject: match ($this->purpose) {
                VerificationPurpose::EmailVerification => "Seu código de confirmação do EcoMap: {$this->code}",
                VerificationPurpose::PasswordReset => "Código para redefinir sua senha do EcoMap: {$this->code}",
                VerificationPurpose::AccountUnlock => 'Sua conta do EcoMap foi bloqueada por segurança',
            },
        );
    }

    public function content(): Content
    {
        [$title, $paragraphs, $notice] = match ($this->purpose) {
            VerificationPurpose::EmailVerification => [
                'Confirme seu e-mail',
                [
                    'Que bom ter você no EcoMap! Falta só um passo para sua conta ficar completa.',
                    'Digite o código abaixo no app para confirmar que este e-mail é seu. Depois disso, você já pode sugerir novos pontos de coleta.',
                ],
                'Não criou uma conta no EcoMap? Pode ignorar esta mensagem: sem o código, ninguém confirma este e-mail.',
            ],
            VerificationPurpose::PasswordReset => [
                'Redefinição de senha',
                [
                    'Recebemos um pedido para redefinir a senha da sua conta no EcoMap.',
                    'Digite o código abaixo no app e, em seguida, crie uma nova senha. Ao trocar a senha, todos os aparelhos conectados à sua conta são desconectados.',
                ],
                'Não pediu para redefinir a senha? Ignore esta mensagem: sua senha atual continua valendo. Se isso se repetir, troque sua senha em Perfil > Segurança.',
            ],
            VerificationPurpose::AccountUnlock => [
                'Sua conta foi bloqueada por segurança',
                [
                    'Detectamos várias tentativas de entrar na sua conta com a senha errada. Para proteger seus dados, bloqueamos o acesso por '.config('ecomap.auth.lockout_minutes').' minutos.',
                    'Se foi você, pode esperar o bloqueio acabar ou digitar o código abaixo no app para desbloquear agora.',
                    'Confira abaixo de onde vieram as tentativas.',
                ],
                'Não reconhece essas tentativas? Alguém pode estar tentando adivinhar sua senha. Depois de desbloquear, troque a senha em Perfil > Segurança e desconecte os aparelhos que você não conhece.',
            ],
        };

        return new Content(
            html: 'mail.layout',
            text: 'mail.text',
            with: [
                'title' => $title,
                'preheader' => "Seu código: {$this->code}",
                'userName' => $this->userName,
                'paragraphs' => $paragraphs,
                'code' => $this->code,
                'attemptRows' => array_map(fn (array $a) => [
                    'when' => Carbon::parse($a['at'])->setTimezone('America/Fortaleza')->format('d/m/Y \à\s H:i'),
                    'device' => $a['device_name'] ?: 'Aparelho sem nome',
                    'ip' => $a['ip'],
                ], $this->attempts),
                'notice' => $notice,
            ],
        );
    }
}
