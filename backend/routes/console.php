<?php

use App\Services\RetentionService;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

/*
| Tarefas agendadas. No servidor, configure o cron:
|   * * * * * cd /caminho/backend && php artisan schedule:run >> /dev/null 2>&1
*/

Artisan::command('ecomap:apply-retention', function (RetentionService $retention) {
    $result = $retention->apply();
    foreach ($result as $key => $count) {
        $this->line("{$key}: {$count}");
    }
})->purpose('Aplica os prazos de retenção de dados definidos em app_settings (LGPD).');

Schedule::command('ecomap:apply-retention')->dailyAt('03:30')->withoutOverlapping();
