<?php

namespace App\Enums;

/** Documentos legais exibidos no app (GET legal/{document}). */
enum LegalDocument: string
{
    case TermsOfUse = 'terms-of-use';
    case PrivacyPolicy = 'privacy-policy';

    public function settingKey(): string
    {
        return match ($this) {
            self::TermsOfUse => 'legal.terms_of_use',
            self::PrivacyPolicy => 'legal.privacy_policy',
        };
    }

    public function consentType(): ConsentType
    {
        return match ($this) {
            self::TermsOfUse => ConsentType::TermsOfUse,
            self::PrivacyPolicy => ConsentType::PrivacyPolicy,
        };
    }

    public function title(): string
    {
        return match ($this) {
            self::TermsOfUse => 'Termos de uso',
            self::PrivacyPolicy => 'Política de privacidade',
        };
    }
}
