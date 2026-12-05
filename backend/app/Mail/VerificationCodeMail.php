<?php

namespace App\Mail;

use App\Enums\VerificationPurpose;
use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

class VerificationCodeMail extends Mailable implements ShouldQueue
{
    use Queueable, SerializesModels;

    public function __construct(
        public readonly VerificationPurpose $purpose,
        public readonly string $code,
        public readonly string $userName,
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(subject: $this->purpose === VerificationPurpose::EmailVerification
            ? 'Seu código de verificação do EcoMap'
            : 'Código para redefinir sua senha do EcoMap');
    }

    public function content(): Content
    {
        $intro = $this->purpose === VerificationPurpose::EmailVerification
            ? 'Use o código abaixo no app para confirmar seu e-mail.'
            : 'Use o código abaixo no app para criar uma nova senha.';

        return new Content(
            text: 'mail.text',
            with: [
                'lines' => [
                    "Olá, {$this->userName}!",
                    $intro,
                    "Código: {$this->code}",
                    'O código vale por 15 minutos. Se você não pediu este código, ignore esta mensagem.',
                ],
            ],
        );
    }
}
