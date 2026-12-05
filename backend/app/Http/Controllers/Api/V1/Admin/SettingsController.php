<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Services\AdminActivityLogger;
use App\Services\SettingsService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SettingsController extends Controller
{
    public function __construct(private readonly SettingsService $settings) {}

    public function show(): JsonResponse
    {
        return response()->json(['data' => $this->present()]);
    }

    /** Alteração exige senha confirmada (middleware) e fica no histórico. */
    public function update(Request $request, AdminActivityLogger $audit): JsonResponse
    {
        $data = $request->validate(['settings' => ['required', 'array', 'min:1']]);
        $changes = $this->settings->update($data['settings'], $request->user());

        if ($changes) {
            $audit->log($request->user(), 'settings.updated', 'app_settings', $changes);
        }

        return response()->json([
            'message' => $changes ? 'Configurações salvas.' : 'Nada foi alterado.',
            'data' => $this->present(),
        ]);
    }

    private function present(): array
    {
        $values = $this->settings->all();

        return collect(SettingsService::definitions())->map(fn ($def, $key) => [
            'key' => $key,
            'group' => $def['group'],
            'label' => $def['label'],
            'type' => $def['type'],
            'min' => $def['min'] ?? null,
            'max' => $def['max'] ?? null,
            'value' => $values[$key],
        ])->values()->all();
    }
}
