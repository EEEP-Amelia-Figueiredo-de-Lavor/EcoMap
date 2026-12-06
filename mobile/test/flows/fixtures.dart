// Dados FICTÍCIOS para captura de telas (baseados em backend/database/seeders).
import 'dart:math' as math;

import '../support/fakes.dart';

const centerLat = -23.5505;
const centerLng = -46.6333;

final wasteCats = <Map<String, dynamic>>[
  _cat('Papel', 'papel', '#0596FF', 'paper', 'none', 12),
  _cat('Metal', 'metal', '#FFD600', 'metal', 'low', 8),
  _cat('Vidro', 'vidro', '#6CC823', 'glass', 'low', 9),
  _cat(
    'Plástico e derivados',
    'plastico-e-derivados',
    '#FF0000',
    'plastic',
    'low',
    14,
  ),
  _cat(
    'Eletrônicos e recarregáveis',
    'eletronicos-e-recarregaveis',
    '#FF8A00',
    'electronics',
    'high',
    5,
  ),
  _cat('Matéria orgânica', 'materia-organica', '#5B2C00', 'organic', 'low', 3),
  _cat('Madeira', 'madeira', '#000000', 'wood', 'low', 2),
];

Map<String, dynamic> _cat(
  String n,
  String s,
  String c,
  String i,
  String h,
  int pc,
) => {
  'uuid': 'cat-$s',
  'name': n,
  'slug': s,
  'color_hex': c,
  'icon_key': i,
  'hazard_level': h,
  'description': 'Materiais de $n.',
  'disposal_guidance': 'Descarte limpo e seco. Separe por tipo e leve ao ponto de coleta mais próximo.',
  'health_risk_notes': 'O descarte incorreto contamina o solo e a água e pode causar ferimentos a quem faz a coleta.',
  'sort_order': 0,
  'is_active': true,
  'points_count': pc,
};

Map<String, dynamic> pointCat(String slug, [String? cond]) {
  final c = wasteCats.firstWhere((e) => e['slug'] == slug);
  return {
    'uuid': c['uuid'],
    'name': c['name'],
    'slug': slug,
    'color_hex': c['color_hex'],
    'icon_key': c['icon_key'],
    'conditions': cond,
  };
}

const _types = [
  ('ecoponto', 'Ecoponto'),
  ('cooperative', 'Cooperativa de reciclagem'),
  ('retail', 'Comércio'),
  ('pharmacy', 'Farmácia'),
  ('health_facility', 'Unidade de saúde'),
  ('company', 'Empresa'),
  ('public_agency', 'Órgão público'),
  ('other', 'Outro'),
];

final _demo = [
  (
    'Ecoponto Central',
    120,
    -80,
    ['papel', 'metal', 'vidro', 'plastico-e-derivados'],
  ),
  (
    'Cooperativa de Reciclagem',
    -450,
    300,
    ['papel', 'plastico-e-derivados', 'metal'],
  ),
  ('Farmácia do Bairro', 800, 650, ['eletronicos-e-recarregaveis']),
  (
    'Supermercado Coleta Seletiva',
    -900,
    -700,
    ['vidro', 'plastico-e-derivados', 'metal'],
  ),
  ('Ponto de Eletrônicos', 1500, -200, ['eletronicos-e-recarregaveis']),
  ('Horta Comunitária', -1300, 1100, ['materia-organica']),
  ('Marcenaria Parceira', 2100, 1400, ['madeira']),
  ('Posto de Entrega Voluntária', 300, 1800, ['papel', 'vidro']),
  ('Escola Parceira', -2000, -300, ['papel', 'plastico-e-derivados']),
];

List<Map<String, dynamic>> schedules() => [
  for (var d = 1; d <= 5; d++)
    {'weekday': d, 'opens_at': '08:00', 'closes_at': '17:00'},
  {'weekday': 6, 'opens_at': '08:00', 'closes_at': '12:00'},
];

Map<String, dynamic> address(int i) => {
  'street': 'Rua de Exemplo',
  'number': '${100 + i * 10}',
  'neighborhood': 'Bairro de Exemplo',
  'city': 'Cidade de Exemplo',
  'state': 'EX',
  'postal_code': '01000-000',
  'formatted':
      'Rua de Exemplo, ${100 + i * 10} - Bairro de Exemplo, Cidade de Exemplo - EX',
};

Map<String, dynamic> point(int i, {String? status}) {
  final (name, north, east, cats) = _demo[i % _demo.length];
  final lat = centerLat + north / 111320;
  final lng = centerLng + east / (111320 * math.cos(centerLat * math.pi / 180));
  final t = _types[i % _types.length];
  return {
    'uuid': 'p$i',
    'name': name,
    'point_type': {'value': t.$1, 'label': t.$2},
    'address': address(i),
    'latitude': lat,
    'longitude': lng,
    'description': 'Ponto fictício criado para testes do EcoMap.',
    'phone': '(11) 3000-00${10 + i}',
    'email': i.isEven ? 'contato@example.com' : null,
    'website': i % 3 == 0 ? 'https://example.com' : null,
    'distance_m': 180 + i * 370,
    'categories': [
      for (final c in cats) pointCat(c, c == 'metal' ? 'Somente latas' : null),
    ],
    'schedules': schedules(),
    'opening_status': i.isEven
        ? {'state': 'open', 'label': 'Aberto agora · fecha às 17:00'}
        : {'state': 'closed', 'label': 'Fechado · abre amanhã às 08:00'},
    if (status != null) ...{
      'status': {
        'value': status,
        'label': switch (status) {
          'pending' => 'Em avaliação',
          'active' => 'Ativo',
          'inactive' => 'Inativo',
          _ => 'Recusado',
        },
      },
      'is_suggestion': status == 'pending',
      'possible_duplicate': i == 1,
      'submitted_by': {
        'name': 'Maria Exemplo',
        'email_masked': 'ma***@example.com',
        'member_since': '2026-03-10T10:00:00Z',
        'suggestions': {'total': 6, 'approved': 4, 'rejected': 1},
      },
      'reviews': [
        if (status != 'pending')
          {
            'previous_status': 'pending',
            'new_status': status,
            'reviewer': 'Moderação',
            'created_at': '2026-11-20T14:00:00Z',
          },
      ],
      'created_at': '2026-11-${10 + i}T10:00:00Z',
      'updated_at': '2026-11-${12 + i}T10:00:00Z',
    },
  };
}

Map<String, dynamic> suggestion(int i, String status) => {
  ...point(i),
  'status': {
    'value': status,
    'label': switch (status) {
      'pending' => 'Em avaliação',
      'active' => 'Aprovada',
      _ => 'Recusada',
    },
  },
  'is_on_map': status == 'active',
  'rejection': status == 'rejected'
      ? {
          'reason': 'Local não encontrado',
          'comment': 'Não encontramos este local no endereço informado.',
        }
      : null,
  'created_at': '2026-11-${10 + i}T10:00:00Z',
  'reviewed_at': status == 'pending' ? null : '2026-11-${14 + i}T10:00:00Z',
};

Map<String, dynamic> me({bool admin = false}) => {
  'uuid': admin ? 'u-admin' : 'u-cid',
  'name': admin ? 'Ana Exemplo Admin' : 'Maria Exemplo da Silva',
  'email': admin ? 'admin@example.com' : 'maria@example.com',
  'email_verified': true,
  'phone': '(11) 90000-0000',
  'cpf_masked': '***.456.789-**',
  'is_admin': admin,
  'role': admin
      ? {
          'id': 1,
          'name': 'Super administrador',
          'is_system': true,
          'permissions': [
            'collection_points.review',
            'collection_points.manage',
            'users.manage',
            'admins.manage',
            'roles.manage',
            'waste_categories.manage',
            'contents.manage',
            'settings.manage',
            'activity_logs.view',
            'statistics.view',
            'users.view',
            'collection_points.view',
            'content_categories.manage',
            'roles.view',
          ],
        }
      : null,
  'two_factor_enabled': admin,
  'must_change_password': false,
  'status': 'active',
  'created_at': '2026-03-10T10:00:00Z',
  'suggestions_count': 3,
};

final contentCats = [
  {
    'uuid': 'cc1',
    'name': 'Descarte correto',
    'slug': 'descarte-correto',
    'sort_order': 1,
    'is_active': true,
    'contents_count': 4,
  },
  {
    'uuid': 'cc2',
    'name': 'Saúde e meio ambiente',
    'slug': 'saude-e-meio-ambiente',
    'sort_order': 2,
    'is_active': true,
    'contents_count': 2,
  },
  {
    'uuid': 'cc3',
    'name': 'Reciclagem',
    'slug': 'reciclagem',
    'sort_order': 3,
    'is_active': true,
    'contents_count': 3,
  },
];

final _articles = [
  (
    'Como separar o lixo em casa',
    'Um passo a passo simples para separar recicláveis, orgânicos e rejeitos.',
    0,
  ),
  (
    'Por que pilhas não vão no lixo comum',
    'Entenda os riscos dos metais pesados para a saúde e o meio ambiente.',
    1,
  ),
  (
    'O caminho do vidro depois da coleta',
    'Do ponto de coleta à nova embalagem: como o vidro é reciclado.',
    2,
  ),
  (
    'Óleo de cozinha: onde descartar',
    'Um litro de óleo pode contaminar milhares de litros de água.',
    0,
  ),
  (
    'Compostagem doméstica para iniciantes',
    'Transforme restos de alimentos em adubo em poucas semanas.',
    2,
  ),
];

Map<String, dynamic> article(int i, {bool full = false, String? status}) {
  final (t, s, c) = _articles[i % _articles.length];
  return {
    'uuid': 'a$i',
    'title': t,
    'slug': 'artigo-$i',
    'summary': s,
    if (full)
      'body':
          '## Por que isso importa\n\n$s O descarte correto reduz a contaminação do solo e da água e protege quem trabalha na coleta.\n\n## Passo a passo\n\n1. Separe os materiais por tipo.\n2. Limpe embalagens antes de descartar.\n3. Leve ao ponto de coleta mais próximo.\n\n> Dica: use o mapa do EcoMap para encontrar pontos que aceitam cada material.\n\nTexto fictício para testes.',
    'source_reference': 'Fonte fictícia de exemplo',
    'reading_time_minutes': 3 + i,
    'category': contentCats[c],
    'status': {
      'value': status ?? 'published',
      'label': status == 'draft' ? 'Rascunho' : 'Publicado',
    },
    'cover_url': null,
    'published_at': '2026-11-0${1 + i}T10:00:00Z',
    'updated_at': '2026-11-0${2 + i}T10:00:00Z',
  };
}

Map<String, dynamic> page(List items) => {
  'data': items,
  'meta': {
    'current_page': 1,
    'last_page': 1,
    'total': items.length,
    'per_page': 20,
  },
};

Map<String, dynamic> adminUser(int i) => {
  'uuid': 'u$i',
  'name': [
    'João Pereira (exemplo)',
    'Carla Souza (exemplo)',
    'Pedro Lima (exemplo)',
    'Lúcia Martins (exemplo)',
    'Rafael Costa (exemplo)',
  ][i % 5],
  'email': 'pessoa$i@example.com',
  'email_verified': i != 2,
  'cpf_masked': '***.${100 + i}.789-**',
  'phone': '(11) 9000$i-0000',
  'status': i == 3
      ? {'value': 'suspended', 'label': 'Suspenso'}
      : {'value': 'active', 'label': 'Ativo'},
  'role': i == 0 ? {'id': 2, 'name': 'Moderador', 'is_system': false} : null,
  'two_factor_enabled': i == 0,
  'last_login_at': '2026-12-0${1 + i}T09:00:00Z',
  'created_at': '2026-0${1 + i}-15T10:00:00Z',
  'devices_count': i + 1,
};

/// Roteia cada requisição para dados fictícios. [mode]: normal | empty | error.
FakeHandler handlerFor({
  bool admin = false,
  bool signedIn = true,
  String mode = 'normal',
}) {
  return (FakeRequest r) {
    final p = r.path;
    if (p == 'me' && r.method == 'GET') {
      return signedIn
          ? (200, {'data': me(admin: admin)})
          : (401, {'message': 'Unauthenticated.'});
    }
    if (mode == 'error' && r.method == 'GET') {
      return (500, {'message': 'Erro interno.'});
    }
    final empty = mode == 'empty';
    switch (p) {
      case 'waste-categories':
        return (200, {'data': empty ? [] : wasteCats});
      case 'collection-points':
        return (
          200,
          {
            'data': empty ? [] : [for (var i = 0; i < 9; i++) point(i)],
          },
        );
      case 'content-categories':
        return (200, {'data': contentCats});
      case 'educational-contents':
        return (
          200,
          page(empty ? [] : [for (var i = 0; i < 5; i++) article(i)]),
        );
      case 'me/collection-point-suggestions':
        return (
          200,
          page(
            empty
                ? []
                : [
                    suggestion(0, 'pending'),
                    suggestion(1, 'active'),
                    suggestion(2, 'rejected'),
                  ],
          ),
        );
      case 'me/devices':
        return (
          200,
          {
            'data': [
              {
                'uuid': 'd1',
                'name': 'Celular Android',
                'last_used_at': '2026-12-05T08:00:00Z',
                'created_at': '2026-10-01T10:00:00Z',
                'is_current': true,
              },
              {
                'uuid': 'd2',
                'name': 'Windows (NOTEBOOK)',
                'last_used_at': '2026-12-01T18:00:00Z',
                'created_at': '2026-09-01T10:00:00Z',
                'is_current': false,
              },
            ],
          },
        );
      case 'me/consents':
        return (
          200,
          {
            'data': [
              {
                'type': 'terms',
                'label': 'Termos de uso',
                'optional': false,
                'granted': true,
                'document_version': '1.0',
                'granted_at': '2026-03-10T10:00:00Z',
              },
              {
                'type': 'privacy',
                'label': 'Política de privacidade',
                'optional': false,
                'granted': true,
                'document_version': '1.0',
                'granted_at': '2026-03-10T10:00:00Z',
              },
              {
                'type': 'location',
                'label': 'Usar minha localização para mostrar pontos próximos',
                'optional': true,
                'granted': true,
                'granted_at': '2026-03-10T10:00:00Z',
              },
              {
                'type': 'marketing',
                'label': 'Receber novidades por e-mail',
                'optional': true,
                'granted': false,
              },
            ],
          },
        );
      case 'me/two-factor':
        return (
          200,
          {
            'secret': 'JBSWY3DPEHPK3PXP',
            'otpauth_url': 'otpauth://totp/EcoMap:exemplo?secret=JBSWY3DPEHPK3PXP&issuer=EcoMap',
          },
        );
      case 'geocoding/reverse':
        return (200, {'data': address(0)});
      case 'admin/dashboard':
        return (
          200,
          {
            'data': {
              'pending_suggestions': 3,
              'users': 1284,
              'active_points': 53,
              'published_contents': 9,
            },
          },
        );
      case 'admin/statistics':
        return (
          200,
          {
            'data': {
              'points_by_category': [
                for (final c in wasteCats)
                  {...c, 'active_points': c['points_count']},
              ],
              'points_by_city': [
                {
                  'city': 'Cidade de Exemplo',
                  'state': 'EX',
                  'active_points': 41,
                },
                {'city': 'Vila Fictícia', 'state': 'EX', 'active_points': 12},
              ],
              'suggestions_last_30_days': {
                'received': 27,
                'approved': 18,
                'rejected': 6,
              },
              'rejection_reasons': [
                {'label': 'Local não encontrado', 'total': 3},
                {'label': 'Duplicado', 'total': 2},
                {'label': 'Informações incompletas', 'total': 1},
              ],
              'contents': {'published': 9, 'draft': 2},
            },
          },
        );
      case 'admin/collection-points':
        final st = r.query['status'] ?? 'active';
        return (
          200,
          page(
            empty
                ? []
                : [
                    for (var i = 0; i < 6; i++)
                      point(
                        i,
                        status: st == 'pending'
                            ? 'pending'
                            : (i == 4 ? 'inactive' : 'active'),
                      ),
                  ],
          ),
        );
      case 'admin/waste-categories':
        return (200, {'data': wasteCats});
      case 'admin/content-categories':
        return (200, {'data': contentCats});
      case 'admin/educational-contents':
        return (
          200,
          page([
            for (var i = 0; i < 5; i++)
              article(i, status: i == 3 ? 'draft' : null),
          ]),
        );
      case 'admin/users':
        return (200, page([for (var i = 0; i < 5; i++) adminUser(i)]));
      case 'admin/roles':
        return (
          200,
          {
            'data': [
              {
                'id': 1,
                'name': 'Super administrador',
                'description': 'Acesso total',
                'is_system': true,
                'permissions': ['*'],
                'users_count': 1,
              },
              {
                'id': 2,
                'name': 'Moderador',
                'description':
                    'Avalia sugestões de pontos e acompanha estatísticas',
                'is_system': false,
                'permissions': ['collection_points.review'],
                'users_count': 3,
              },
            ],
          },
        );
      case 'admin/permissions':
        return (
          200,
          {
            'data': [
              {
                'slug': 'collection_points.review',
                'group': 'Pontos',
                'description': 'Avaliar sugestões',
              },
              {
                'slug': 'collection_points.manage',
                'group': 'Pontos',
                'description': 'Gerenciar pontos',
              },
              {
                'slug': 'users.manage',
                'group': 'Usuários',
                'description': 'Gerenciar usuários',
              },
            ],
          },
        );
      case 'admin/activity-logs':
        return (
          200,
          page([
            for (var i = 0; i < 6; i++)
              {
                'id': i + 1,
                'actor': {
                  'name': 'Ana Exemplo Admin',
                  'email_masked': 'ad***@example.com',
                },
                'action': [
                  'point.approved',
                  'point.rejected',
                  'user.suspended',
                  'content.published',
                  'settings.updated',
                  'auth.login',
                ][i],
                'entity_type': 'collection_point',
                'changes': {
                  'status': ['pending', 'active'],
                },
                'ip_address': '192.0.2.${10 + i}',
                'user_agent': 'EcoMap/0.1 (Windows)',
                'created_at': '2026-12-0${1 + i}T1$i:00:00Z',
              },
          ]),
        );
      case 'admin/settings':
        return (
          200,
          {
            'data': [
              {
                'key': 'search_radius_km',
                'group': 'Mapa',
                'label': 'Raio de busca (km)',
                'type': 'int',
                'min': 1,
                'max': 50,
                'value': 10,
              },
              {
                'key': 'suggestions_per_day',
                'group': 'Sugestões',
                'label': 'Sugestões por dia por pessoa',
                'type': 'int',
                'min': 1,
                'max': 20,
                'value': 5,
              },
              {
                'key': 'session_minutes_admin',
                'group': 'Segurança',
                'label': 'Sessão de administrador (minutos)',
                'type': 'int',
                'min': 5,
                'max': 240,
                'value': 30,
              },
            ],
          },
        );
    }
    if (p.startsWith('legal/')) {
      return (
        200,
        {
          'data': {
            'title': 'Termos de uso',
            'version': '1.0',
            'body': '## 1. Aceitação\n\nTexto fictício dos termos de uso do EcoMap para fins de teste.\n\n## 2. Uso do serviço\n\nO EcoMap ajuda a encontrar pontos de coleta. Texto de exemplo.',
          },
        },
      );
    }
    if (p.startsWith('collection-points/')) return (200, {'data': point(0)});
    if (p.startsWith('educational-contents/')) {
      return (200, {'data': article(1, full: true)});
    }
    if (p.startsWith('me/collection-point-suggestions/')) {
      return (200, {'data': suggestion(2, 'rejected')});
    }
    if (p.startsWith('admin/collection-points/') && p.endsWith('/nearby')) {
      return (
        200,
        {
          'data': [point(3, status: 'active'), point(4, status: 'active')],
        },
      );
    }
    if (p.startsWith('admin/collection-points/')) {
      return (200, {'data': point(1, status: 'pending')});
    }
    if (p.startsWith('admin/users/')) {
      return (
        200,
        {
          'data': adminUser(1),
          'consents': [],
          'suggestions': [suggestion(0, 'pending')],
          'is_last_system_admin': false,
        },
      );
    }
    if (p.startsWith('admin/educational-contents/')) {
      return (200, {'data': article(0, full: true)});
    }
    return (200, {'data': []});
  };
}
