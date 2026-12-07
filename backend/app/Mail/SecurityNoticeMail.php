<?php

namespace App\Mail;

use Illuminate\Bus\Queueable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Mail\Mailable;
use Illuminate\Mail\Mailables\Address;
use Illuminate\Mail\Mailables\Content;
use Illuminate\Mail\Mailables\Envelope;
use Illuminate\Queue\SerializesModels;

/** Alertas de segurança (novo aparelho, perfil administrativo recebido etc.). */
class SecurityNoticeMail extends Mailable implements ShouldQueue
{
    use Queueable, SerializesModels;

    /**
     * @param  list<string>  $paragraphs
     */
    public function __construct(
        public readonly string $subjectLine,
        public readonly string $userName,
        public readonly array $paragraphs,
        public readonly ?string $notice = null,
    ) {}

    public function envelope(): Envelope
    {
        return new Envelope(
            from: new Address((string) config('mail.from.address'), (string) config('ecomap.mail.from_name')),
            subject: $this->subjectLine,
        );
    }

    public function content(): Content
    {
        return new Content(
            html: 'mail.layout',
            text: 'mail.text',
            with: [
                'title' => $this->subjectLine,
                'preheader' => $this->paragraphs[0] ?? null,
                'userName' => $this->userName,
                'paragraphs' => $this->paragraphs,
                'code' => null,
                'attemptRows' => [],
                'notice' => $this->notice,
            ],
        );
    }
}
