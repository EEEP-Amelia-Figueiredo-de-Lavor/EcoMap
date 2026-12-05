<?php

namespace App\Http\Controllers\Api\V1\Admin;

use App\Enums\UserStatus;
use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\GrantRoleRequest;
use App\Http\Requests\Admin\ReasonRequest;
use App\Http\Resources\Admin\AdminUserResource;
use App\Http\Resources\ConsentResource;
use App\Http\Resources\SuggestionResource;
use App\Models\CollectionPoint;
use App\Models\Role;
use App\Models\User;
use App\Services\AccountService;
use App\Services\AdminActivityLogger;
use App\Services\RoleService;
use App\Services\UserAdminService;
use App\Support\Cpf;
use App\Support\Pagination;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Validation\Rule;

class UserController extends Controller
{
    public function __construct(
        private readonly UserAdminService $users,
        private readonly RoleService $roles,
        private readonly AdminActivityLogger $audit,
    ) {}

    public function index(Request $request): AnonymousResourceCollection
    {
        $request->validate([
            'status' => ['sometimes', 'nullable', Rule::enum(UserStatus::class)],
            'type' => ['sometimes', 'nullable', Rule::in(['citizen', 'admin'])],
            'role_id' => ['sometimes', 'nullable', 'integer'],
            'search' => ['sometimes', 'nullable', 'string', 'max:190'],
            'verified' => ['sometimes', 'boolean'],
        ]);

        $query = User::query()->with('role')
            ->when($request->filled('status'), fn ($q) => $q->where('status', $request->input('status')))
            ->when($request->input('type') === 'citizen', fn ($q) => $q->whereNull('role_id'))
            ->when($request->input('type') === 'admin', fn ($q) => $q->whereNotNull('role_id'))
            ->when($request->filled('role_id'), fn ($q) => $q->where('role_id', $request->integer('role_id')))
            ->when($request->has('verified'), fn ($q) => $request->boolean('verified')
                ? $q->whereNotNull('email_verified_at')
                : $q->whereNull('email_verified_at'));

        if ($request->filled('search')) {
            $term = trim((string) $request->input('search'));
            $query->where(function ($q) use ($term) {
                $like = '%'.addcslashes($term, '%_\\').'%';
                $q->where('name', 'like', $like)->orWhere('email', 'like', $like);
                if (Cpf::isValid($term)) {
                    $q->orWhere('cpf_hash', Cpf::hash($term));
                }
            });
        }

        return AdminUserResource::collection($query->orderBy('name')->paginate(Pagination::perPage($request))->withQueryString());
    }

    /** Detalhe com dados completos: o acesso fica registrado. */
    public function show(Request $request, User $user, AccountService $account): JsonResponse
    {
        $this->audit->log($request->user(), 'user.viewed', $user);

        $suggestions = CollectionPoint::withTrashed()->where('submitted_by_user_id', $user->id)
            ->with(['wasteCategories', 'reviews'])->latest()->limit(20)->get();

        return response()->json([
            'data' => (new AdminUserResource($user->load('role')))->detailed(),
            'consents' => ConsentResource::collection($account->consents($user)),
            'suggestions' => SuggestionResource::collection($suggestions),
            'is_last_system_admin' => $this->roles->isLastSystemAdmin($user),
        ]);
    }

    public function suspend(ReasonRequest $request, User $user): JsonResponse
    {
        $this->users->suspend($request->user(), $user, (string) $request->input('reason'));

        return response()->json(['message' => 'Usuário suspenso. Os aparelhos dele foram desconectados.']);
    }

    public function reactivate(ReasonRequest $request, User $user): JsonResponse
    {
        $this->users->reactivate($request->user(), $user, (string) $request->input('reason'));

        return response()->json(['message' => 'Usuário reativado.']);
    }

    public function grantRole(GrantRoleRequest $request, User $user): JsonResponse
    {
        $this->roles->grant($request->user(), $user, Role::query()->findOrFail($request->integer('role_id')));

        return response()->json(['message' => 'Perfil concedido. O usuário recebeu um e-mail com as instruções.']);
    }

    public function revokeRole(Request $request, User $user): JsonResponse
    {
        $this->roles->revoke($request->user(), $user);

        return response()->json(['message' => 'Perfil removido. Os aparelhos do usuário foram desconectados.']);
    }

    /** Desconectar todos os aparelhos de um administrador (permissão admins.manage). */
    public function disconnectDevices(Request $request, User $user): JsonResponse
    {
        abort_unless($user->isAdmin(), 404);
        $count = $this->users->disconnectDevices($request->user(), $user);

        return response()->json(['message' => 'Aparelhos desconectados.', 'disconnected' => $count]);
    }
}
