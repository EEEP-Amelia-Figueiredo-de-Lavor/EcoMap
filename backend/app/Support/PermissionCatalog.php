<?php

namespace App\Support;

/**
 * Permissões granulares da área administrativa. Fonte única para o seeder,
 * os Gates e a tela de perfis.
 */
final class PermissionCatalog
{
    /** @return array<string, array{group: string, description: string}> */
    public static function all(): array
    {
        return [
            'collection_points.view' => ['group' => 'Pontos de coleta', 'description' => 'Ver pontos de coleta de qualquer situação'],
            'collection_points.manage' => ['group' => 'Pontos de coleta', 'description' => 'Cadastrar, editar, ativar e desativar pontos'],
            'collection_points.review' => ['group' => 'Pontos de coleta', 'description' => 'Aprovar e recusar pontos sugeridos'],
            'waste_categories.manage' => ['group' => 'Categorias', 'description' => 'Gerenciar categorias de resíduos'],
            'content_categories.manage' => ['group' => 'Conteúdos', 'description' => 'Gerenciar categorias de conteúdo'],
            'contents.manage' => ['group' => 'Conteúdos', 'description' => 'Criar, editar, publicar e arquivar conteúdos educativos'],
            'users.view' => ['group' => 'Usuários', 'description' => 'Listar e ver usuários'],
            'users.manage' => ['group' => 'Usuários', 'description' => 'Suspender e reativar usuários'],
            'admins.manage' => ['group' => 'Administração', 'description' => 'Dar e remover perfil administrativo e desconectar aparelhos de administradores'],
            'roles.manage' => ['group' => 'Administração', 'description' => 'Criar perfis e editar permissões'],
            'activity_logs.view' => ['group' => 'Administração', 'description' => 'Ver o histórico de atividades'],
            'settings.manage' => ['group' => 'Administração', 'description' => 'Alterar configurações gerais e textos legais'],
            'statistics.view' => ['group' => 'Administração', 'description' => 'Ver estatísticas'],
        ];
    }

    /** @return list<string> */
    public static function slugs(): array
    {
        return array_keys(self::all());
    }

    /** Permissões do perfil "Moderador" criado pelo DemoSeeder. */
    public static function moderator(): array
    {
        return ['collection_points.view', 'collection_points.review', 'statistics.view'];
    }
}
