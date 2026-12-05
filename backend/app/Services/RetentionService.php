<?php

namespace App\Services;

use App\Models\AdminActivityLog;
use App\Models\User;
use App\Models\UserConsent;
use App\Models\VerificationCode;

/** Aplica os prazos de retenção definidos em app_settings (tarefa diária). */
class RetentionService
{
    public function __construct(private readonly SettingsService $settings) {}

    /** @return array<string, int> */
    public function apply(): array
    {
        $codesDays = $this->settings->int('retention.verification_codes_days');
        $codes = VerificationCode::query()
            ->where(fn ($q) => $q->where('used_at', '<', now()->subDays($codesDays))
                ->orWhere('expires_at', '<', now()->subDays($codesDays)))
            ->delete();

        $ipMonths = $this->settings->int('retention.admin_logs_ip_months');
        $anonymized = AdminActivityLog::query()
            ->where('created_at', '<', now()->subMonths($ipMonths))
            ->where(fn ($q) => $q->whereNotNull('ip_address')->orWhereNotNull('user_agent'))
            ->update(['ip_address' => null, 'user_agent' => null]);

        $logYears = $this->settings->int('retention.admin_logs_years');
        $logs = AdminActivityLog::query()->where('created_at', '<', now()->subYears($logYears))->delete();

        $consentYears = $this->settings->int('retention.consents_years_after_deletion');
        $deletedUsers = User::onlyTrashed()->where('deleted_at', '<', now()->subYears($consentYears))->pluck('id');
        $consents = UserConsent::query()->whereIn('user_id', $deletedUsers)->delete();

        return [
            'verification_codes_deleted' => $codes,
            'admin_logs_anonymized' => $anonymized,
            'admin_logs_deleted' => $logs,
            'consents_deleted' => $consents,
        ];
    }
}
