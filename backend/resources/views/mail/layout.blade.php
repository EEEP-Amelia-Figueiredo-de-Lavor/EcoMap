@php
    $logoPath = resource_path('images/logo-email.png');
    // No envio real a imagem vai embutida (CID); na pré-visualização, como data URI.
    $logo = isset($message)
        ? $message->embed($logoPath)
        : 'data:image/png;base64,'.base64_encode((string) file_get_contents($logoPath));
    $green = '#0B7A43';
@endphp
<!DOCTYPE html>
<html lang="pt-BR">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <meta name="color-scheme" content="light">
    <title>{{ $title }}</title>
</head>
<body style="margin:0;padding:0;background:#EEF6E8;font-family:Arial,Helvetica,sans-serif;color:#1F2A24;">
    @if (! empty($preheader))
        <div style="display:none;max-height:0;overflow:hidden;opacity:0;">{{ $preheader }}</div>
    @endif
    <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#EEF6E8;padding:24px 12px;">
        <tr>
            <td align="center">
                <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="max-width:560px;background:#FFFFFF;border-radius:16px;overflow:hidden;">
                    <tr>
                        <td align="center" style="background:{{ $green }};padding:28px 24px 22px;">
                            <img src="{{ $logo }}" width="72" height="72" alt="EcoMap" style="display:block;border:0;border-radius:16px;background:#FFFFFF;">
                            <div style="margin-top:10px;font-size:20px;font-weight:bold;color:#FFFFFF;letter-spacing:0.5px;">EcoMap</div>
                            <div style="margin-top:2px;font-size:13px;color:#D6F0DF;">Saiba onde descartar seu lixo corretamente</div>
                        </td>
                    </tr>
                    <tr>
                        <td style="padding:32px 32px 8px;">
                            <h1 style="margin:0 0 16px;font-size:22px;line-height:1.3;color:#14301F;">{{ $title }}</h1>
                            <p style="margin:0 0 14px;font-size:16px;line-height:1.55;">Olá, {{ $userName }}!</p>
                            @foreach ($paragraphs as $paragraph)
                                <p style="margin:0 0 14px;font-size:16px;line-height:1.55;">{{ $paragraph }}</p>
                            @endforeach
                        </td>
                    </tr>

                    @if (! empty($code))
                        <tr>
                            <td align="center" style="padding:8px 32px 4px;">
                                <div style="font-size:13px;color:#5A6B61;margin-bottom:8px;">Seu código</div>
                                <div style="display:inline-block;padding:16px 28px;border:2px dashed {{ $green }};border-radius:12px;background:#F2FAF4;font-family:'Courier New',Courier,monospace;font-size:34px;font-weight:bold;letter-spacing:8px;color:#14301F;-webkit-user-select:all;user-select:all;">{{ $code }}</div>
                                <div style="font-size:13px;color:#5A6B61;margin-top:10px;line-height:1.5;">
                                    Para copiar, toque duas vezes no código (ou toque e segure) e escolha <strong>Copiar</strong>.
                                </div>
                            </td>
                        </tr>
                        <tr>
                            <td style="padding:16px 32px 0;">
                                <p style="margin:0;font-size:14px;line-height:1.5;color:#3D4C43;">
                                    O código vale por <strong>15 minutos</strong> e só pode ser usado uma vez.
                                </p>
                            </td>
                        </tr>
                    @endif

                    @if (! empty($attemptRows))
                        <tr>
                            <td style="padding:24px 32px 0;">
                                <div style="font-size:15px;font-weight:bold;margin-bottom:8px;color:#14301F;">Tentativas de login com senha errada</div>
                                <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="border-collapse:collapse;font-size:14px;">
                                    <tr style="background:#F2FAF4;">
                                        <th align="left" style="padding:8px;border-bottom:1px solid #D7E6DC;">Quando</th>
                                        <th align="left" style="padding:8px;border-bottom:1px solid #D7E6DC;">Aparelho</th>
                                        <th align="left" style="padding:8px;border-bottom:1px solid #D7E6DC;">IP</th>
                                    </tr>
                                    @foreach ($attemptRows as $attempt)
                                        <tr>
                                            <td style="padding:8px;border-bottom:1px solid #EEF3EF;white-space:nowrap;">{{ $attempt['when'] }}</td>
                                            <td style="padding:8px;border-bottom:1px solid #EEF3EF;">{{ $attempt['device'] }}</td>
                                            <td style="padding:8px;border-bottom:1px solid #EEF3EF;white-space:nowrap;">{{ $attempt['ip'] }}</td>
                                        </tr>
                                    @endforeach
                                </table>
                            </td>
                        </tr>
                    @endif

                    @if (! empty($notice))
                        <tr>
                            <td style="padding:24px 32px 0;">
                                <div style="padding:14px 16px;border-left:4px solid #E0A100;background:#FFF8E5;border-radius:8px;font-size:14px;line-height:1.5;color:#4A3B00;">
                                    {{ $notice }}
                                </div>
                            </td>
                        </tr>
                    @endif

                    <tr>
                        <td style="padding:28px 32px 32px;">
                            <p style="margin:0 0 6px;font-size:15px;line-height:1.5;">Um abraço,</p>
                            <p style="margin:0;font-size:15px;line-height:1.5;"><strong>Equipe de Suporte EcoTech</strong><br>
                                <span style="color:#5A6B61;">Responsável pelo EcoMap</span></p>
                        </td>
                    </tr>
                    <tr>
                        <td style="padding:18px 32px;background:#F6F8F6;border-top:1px solid #E3EAE5;font-size:12px;line-height:1.6;color:#6B7A71;">
                            Por segurança, nunca compartilhe seus códigos. A equipe EcoTech nunca pede códigos ou senhas por telefone, WhatsApp ou e-mail.<br>
                            Esta é uma mensagem automática; não é preciso respondê-la.
                        </td>
                    </tr>
                </table>
            </td>
        </tr>
    </table>
</body>
</html>
