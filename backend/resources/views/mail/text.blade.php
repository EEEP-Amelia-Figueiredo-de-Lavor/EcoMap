{{ $title }}

Olá, {{ $userName }}!

@foreach ($paragraphs as $paragraph)
{{ $paragraph }}

@endforeach
@if (! empty($code))
Seu código: {{ $code }}
O código vale por 15 minutos e só pode ser usado uma vez.

@endif
@if (! empty($attemptRows))
Tentativas de login com senha errada:
@foreach ($attemptRows as $attempt)
- {{ $attempt['when'] }} | {{ $attempt['device'] }} | IP {{ $attempt['ip'] }}
@endforeach

@endif
@if (! empty($notice))
{{ $notice }}

@endif
Um abraço,
Equipe de Suporte EcoTech — responsável pelo EcoMap

Por segurança, nunca compartilhe seus códigos. A equipe EcoTech nunca pede códigos ou senhas por telefone, WhatsApp ou e-mail.
Esta é uma mensagem automática; não é preciso respondê-la.
