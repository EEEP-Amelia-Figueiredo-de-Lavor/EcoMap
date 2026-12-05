<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\Admin\ActivityLogResource;
use App\Models\AdminActivityLog;
use App\Models\User;
use App\Support\Pagination;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

/** Histórico somente leitura, com filtros por administrador, ação, entidade e período. */
class ActivityLogController extends Controller
{
    public function index(Request $request): AnonymousResourceCollection
    {
        $request->validate([
            'admin' => ['sometimes', 'nullable', 'uuid'],
            'action' => ['sometimes', 'nullable', 'string', 'max:100'],
            'entity_type' => ['sometimes', 'nullable', 'string', 'max:100'],
            'from' => ['sometimes', 'nullable', 'date'],
            'to' => ['sometimes', 'nullable', 'date'],
        ]);

        $query = AdminActivityLog::query()
            ->leftJoin('users', 'users.id', '=', 'admin_activity_logs.user_id')
            ->select('admin_activity_logs.*', 'users.name as actor_name');

        if ($request->filled('admin')) {
            $id = User::withTrashed()->where('uuid', $request->input('admin'))->value('id');
            $query->where('admin_activity_logs.user_id', $id ?? 0);
        }
        if ($request->filled('action')) {
            $query->where('admin_activity_logs.action', 'like', addcslashes((string) $request->input('action'), '%_\\').'%');
        }
        if ($request->filled('entity_type')) {
            $query->where('admin_activity_logs.entity_type', $request->input('entity_type'));
        }
        if ($request->filled('from')) {
            $query->where('admin_activity_logs.created_at', '>=', $request->date('from')->startOfDay());
        }
        if ($request->filled('to')) {
            $query->where('admin_activity_logs.created_at', '<=', $request->date('to')->endOfDay());
        }

        return ActivityLogResource::collection(
            $query->orderByDesc('admin_activity_logs.created_at')->orderByDesc('admin_activity_logs.id')
                ->paginate(Pagination::perPage($request))->withQueryString(),
        );
    }
}
