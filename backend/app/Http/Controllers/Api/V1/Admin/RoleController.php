<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\RoleRequest;
use App\Http\Resources\Admin\RoleResource;
use App\Models\Role;
use App\Services\RoleService;
use App\Support\PermissionCatalog;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;

class RoleController extends Controller
{
    public function __construct(private readonly RoleService $roles) {}

    public function index(): AnonymousResourceCollection
    {
        return RoleResource::collection(
            Role::query()->with('permissions')->withCount('users')->orderByDesc('is_system')->orderBy('name')->get(),
        );
    }

    public function permissions(): JsonResponse
    {
        $data = collect(PermissionCatalog::all())
            ->map(fn ($p, $slug) => ['slug' => $slug, 'group' => $p['group'], 'description' => $p['description']])
            ->values();

        return response()->json(['data' => $data]);
    }

    public function store(RoleRequest $request): JsonResponse
    {
        $role = $this->roles->create($request->user(), $request->validated());

        return (new RoleResource($role->load('permissions')->loadCount('users')))->additional(['message' => 'Perfil criado.'])
            ->response()->setStatusCode(201);
    }

    public function update(RoleRequest $request, Role $role): RoleResource
    {
        $role = $this->roles->update($request->user(), $role, $request->validated());

        return (new RoleResource($role->load('permissions')->loadCount('users')))->additional(['message' => 'Perfil atualizado.']);
    }

    public function destroy(Request $request, Role $role): JsonResponse
    {
        $this->roles->delete($request->user(), $role);

        return response()->json(['message' => 'Perfil excluído.']);
    }
}
