<?php

namespace App\Enums;

enum ConsentType: string
{
    case TermsOfUse = 'terms_of_use';
    case PrivacyPolicy = 'privacy_policy';
    case Location = 'location';
    case Communications = 'communications';

    /** Consentimentos que o titular pode revogar pelo app. */
    public function isOptional(): bool
    {
        return in_array($this, [self::Location, self::Communications], true);
    }

    public function label(): string
    {
        return match ($this) {
            self::TermsOfUse => 'Termos de uso',
            self::PrivacyPolicy => 'Política de privacidade',
            self::Location => 'Uso da localização',
            self::Communications => 'Receber novidades por e-mail',
        };
    }
}
