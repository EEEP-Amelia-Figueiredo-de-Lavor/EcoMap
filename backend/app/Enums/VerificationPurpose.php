<?php

namespace App\Enums;

enum VerificationPurpose: string
{
    case EmailVerification = 'email_verification';
    case PasswordReset = 'password_reset';
    case AccountUnlock = 'account_unlock';
}
