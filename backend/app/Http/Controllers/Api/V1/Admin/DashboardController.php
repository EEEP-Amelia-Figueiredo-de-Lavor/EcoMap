<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Services\StatisticsService;
use Illuminate\Http\JsonResponse;

class DashboardController extends Controller
{
    public function index(StatisticsService $stats): JsonResponse
    {
        return response()->json(['data' => $stats->dashboard()]);
    }

    public function statistics(StatisticsService $stats): JsonResponse
    {
        return response()->json(['data' => $stats->statistics()]);
    }
}
