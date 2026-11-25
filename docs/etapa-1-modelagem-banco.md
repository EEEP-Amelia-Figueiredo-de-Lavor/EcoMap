# EcoMap — Etapa 1: Modelagem do banco de dados (MySQL)

Status: **revisão 3 — aguardando aprovação final**. Nenhuma migration foi criada e nenhuma alteração foi feita no banco.

Escopo: modelagem relacional completa para os módulos do EcoMap (aplicativo Flutter, API Laravel, painel administrativo e integração com Google Maps).

### Decisões registradas

| # | Questão | Decisão |
|---|---|---|
| 1 | Idioma dos identificadores | Inglês, com **comentários em português** em todas as tabelas e colunas (`COMMENT` do MySQL) |
| 2 | Denúncias ambientais | **Módulo removido** (revisão 3). As tabelas `environmental_reports`, `report_photos` e `report_moderation_history` saíram do modelo. |
| 3 | Perfis por administrador | **Um perfil** (`admins.role_id`) |
| 4 | Turno duplo | **Suportado**: vários intervalos por dia (seção 3.3) |
| 5 | Subcategorias de resíduos | **Não haverá** |
| 6 | Retenção de logs e IPs | Definida na seção 7.1 |
| 7 | Busca textual | **Incluída** (`FULLTEXT` em conteúdos educativos) |
| 8 | Cadastro de pontos por cidadãos | **Permitido, com avaliação**: o ponto entra como pendente e só aparece no mapa após aprovação de um administrador (seção 3.3) |
| 9 | Dados de exemplo | **Serão criados**, identificados como fictícios (seção 7.2) |

---

## 1. Premissas e decisões técnicas

| Tema | Decisão | Motivo |
|---|---|---|
| SGBD | MySQL 8.0.16+ (InnoDB) | Necessário para índices espaciais (`SPATIAL INDEX`), `CHECK` constraints efetivas e funções `ST_*`. |
| Charset | `utf8mb4` / `utf8mb4_unicode_ci` | Suporte completo a acentos e emojis. |
| Tempo | Colunas `DATETIME` em UTC (não `TIMESTAMP`) | `TIMESTAMP` tem limite em 2038. A conversão para fuso horário fica na aplicação. |
| Chave primária | `id BIGINT UNSIGNED AUTO_INCREMENT` | Chave interna, eficiente para joins. |
| Identificador público | `uuid CHAR(36)` em entidades expostas pela API | Evita enumeração de registros (`/points/1`, `/points/2`…). A API nunca expõe o `id` interno. |
| Coordenadas | `latitude DECIMAL(10,7)` e `longitude DECIMAL(10,7)` + coluna espacial `location POINT SRID 4326` com `SPATIAL INDEX` | `DECIMAL(10,7)` tem precisão de ~1 cm. A coluna `POINT` permite consultas de proximidade eficientes (`ST_Distance_Sphere`, `MBRContains`). A coluna espacial é derivada (`STORED`) das duas anteriores, para manter consistência. |
| Nomes de tabelas e colunas | Inglês, `snake_case`, plural | Convenção do Laravel (Eloquent). Os valores de domínio (status etc.) também em inglês. |
| Comentários | Toda tabela e toda coluna recebe `COMMENT` em português, com a descrição da coluna "Observação" deste documento | O banco fica autoexplicativo em ferramentas como DBeaver ou phpMyAdmin. Nas migrations, via `->comment()`. |
| Enumerações | `ENUM` para domínios pequenos e estáveis (status, tipo) | Simples e validado pelo banco. Acrescentar valores exige migration. |
| Exclusão | `deleted_at` (soft delete) em entidades de negócio; tabelas de log são append-only | Preserva o histórico de moderação. Dados pessoais são anonimizados no fluxo de exclusão de conta (LGPD). |
| Arquivos | Banco guarda apenas o **caminho/chave** da imagem; o arquivo fica em storage (disco/S3) | Evita blobs no MySQL e facilita cache e CDN. |
| Google Maps | Nenhuma tabela guarda dados do Google, exceto `google_place_id` (identificador opcional, para evitar duplicidade) | O EcoMap é a fonte de verdade. Chaves de API ficam em variáveis de ambiente, nunca no banco. |

---

## 2. Diagrama de relacionamentos

```mermaid
erDiagram
    roles ||--o{ admins : "perfil"
    roles ||--o{ role_permissions : "possui"
    permissions ||--o{ role_permissions : "concedida em"
    admins ||--o{ educational_contents : "cria/edita"
    admins ||--o{ collection_points : "cadastra/edita/avalia"
    admins ||--o{ collection_point_reviews : "avalia"
    admins ||--o{ app_settings : "altera"
    users ||--o{ user_consents : "aceita"
    users ||--o{ collection_points : "sugere"
    content_categories ||--o{ educational_contents : "classifica"
    waste_categories ||--o{ collection_point_waste_categories : "aceita em"
    collection_points ||--o{ collection_point_waste_categories : "aceita"
    collection_points ||--o{ collection_point_schedules : "funciona em"
    collection_points ||--o{ collection_point_reviews : "histórico de avaliação"
```

Relacionamentos principais:

- **N:N** `collection_points` ↔ `waste_categories` via `collection_point_waste_categories` (um ponto aceita várias categorias; uma categoria está em vários pontos).
- **N:N** `roles` ↔ `permissions` via `role_permissions`.
- **1:N** em todos os demais vínculos.

---

## 3. Tabelas

Convenções: `PK` = chave primária, `FK` = chave estrangeira, `UQ` = único, `IX` = índice. Campos `created_at` e `updated_at` (`DATETIME`) existem em todas as tabelas mutáveis e não são repetidos abaixo.

### 3.1 Usuários e autenticação

#### `users` — cidadãos (aplicativo)

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK, auto-incremento |
| uuid | CHAR(36) | não | UQ |
| name | VARCHAR(150) | não | Dado pessoal |
| email | VARCHAR(190) | não | UQ. Na anonimização, é substituído por hash. |
| email_verified_at | DATETIME | sim | |
| password | VARCHAR(255) | não | Hash bcrypt/argon2id. Nunca em texto puro. |
| phone | VARCHAR(20) | sim | Dado pessoal, opcional |
| status | ENUM('active','suspended') | não | Default `active` |
| last_login_at | DATETIME | sim | |
| deleted_at | DATETIME | sim | Soft delete |

Índices: `UQ(uuid)`, `UQ(email)`.

#### `user_consents` — registro de consentimentos (LGPD)

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| user_id | BIGINT UNSIGNED | não | FK → users.id, `ON DELETE RESTRICT` |
| consent_type | ENUM('terms_of_use','privacy_policy','location','communications') | não | |
| document_version | VARCHAR(20) | não | Versão do termo aceito |
| granted_at | DATETIME | não | |
| revoked_at | DATETIME | sim | |
| ip_address | VARCHAR(45) | sim | IPv4 e IPv6. Dado pessoal, sujeito a retenção. |

Índices: `IX(user_id, consent_type)`.
Regra: registros nunca são apagados; revogação preenche `revoked_at`.

#### `password_reset_tokens` e `personal_access_tokens`

Tabelas padrão do Laravel:
- `personal_access_tokens` (Laravel Sanctum): tokens do aplicativo Flutter. Polimórfica (`tokenable_type` + `tokenable_id`), permitindo tokens para `users` e `admins`, com abilities e expiração.
- `password_reset_tokens`: recuperação de senha.

### 3.2 Administração, perfis e permissões

#### `roles` — perfis administrativos

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| name | VARCHAR(80) | não | UQ. Ex.: "Super administrador", "Moderador" |
| description | VARCHAR(255) | sim | |
| is_system | BOOLEAN | não | Perfis protegidos não podem ser excluídos nem rebaixados pela interface |

#### `permissions` — permissões granulares

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| slug | VARCHAR(120) | não | UQ. Ex.: `collection_points.review`, `collection_points.update` |
| group | VARCHAR(60) | não | Agrupamento para a tela de permissões |
| description | VARCHAR(255) | sim | |

#### `role_permissions` — pivô

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| role_id | BIGINT UNSIGNED | não | PK composta, FK → roles.id, `ON DELETE CASCADE` |
| permission_id | BIGINT UNSIGNED | não | PK composta, FK → permissions.id, `ON DELETE CASCADE` |

#### `admins` — administradores do painel

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| uuid | CHAR(36) | não | UQ |
| role_id | BIGINT UNSIGNED | não | FK → roles.id, `ON DELETE RESTRICT`. Um perfil por administrador. |
| name | VARCHAR(150) | não | |
| email | VARCHAR(190) | não | UQ |
| password | VARCHAR(255) | não | Hash argon2id |
| two_factor_secret | TEXT | sim | Criptografado pela aplicação (Laravel `encrypted`) |
| two_factor_confirmed_at | DATETIME | sim | 2FA recomendado para perfis com permissões críticas |
| status | ENUM('active','suspended') | não | |
| last_login_at | DATETIME | sim | |
| created_by_admin_id | BIGINT UNSIGNED | sim | FK → admins.id, `ON DELETE SET NULL` |
| deleted_at | DATETIME | sim | Soft delete |

Índices: `UQ(uuid)`, `UQ(email)`, `IX(role_id)`.

**Decisão:** administradores ficam separados de `users`. São populações, guards e superfícies de ataque diferentes.

### 3.3 Categorias de resíduos e pontos de coleta

#### `waste_categories` — categorias de resíduos

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| uuid | CHAR(36) | não | UQ |
| name | VARCHAR(120) | não | Ex.: Plástico, Pilhas e baterias |
| slug | VARCHAR(140) | não | UQ |
| description | TEXT | sim | |
| disposal_guidance | TEXT | sim | Orientação de descarte correto |
| health_risk_notes | TEXT | sim | Riscos à saúde e ao meio ambiente |
| hazard_level | ENUM('none','low','medium','high') | não | Nível de periculosidade |
| color_hex | CHAR(7) | sim | Ex.: `#2E7D32`, para o mapa e a interface |
| icon_key | VARCHAR(60) | sim | Chave do ícone no app |
| is_active | BOOLEAN | não | Default `true`. Desativar, nunca apagar, se já houver vínculos. |
| sort_order | SMALLINT UNSIGNED | não | Default 0 |
| deleted_at | DATETIME | sim | Soft delete |

Índices: `UQ(uuid)`, `UQ(slug)`, `IX(is_active, sort_order)`.
Sem hierarquia (sem subcategorias).

#### `collection_points` — pontos de coleta e descarte

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| uuid | CHAR(36) | não | UQ |
| name | VARCHAR(150) | não | |
| description | TEXT | sim | |
| point_type | ENUM('ecoponto','cooperative','retail','pharmacy','health_facility','company','public_agency','other') | não | Tipo de estabelecimento |
| status | ENUM('pending','active','inactive','rejected') | não | Ver regras de avaliação abaixo |
| phone | VARCHAR(20) | sim | |
| email | VARCHAR(190) | sim | |
| website | VARCHAR(255) | sim | |
| street | VARCHAR(190) | não | |
| number | VARCHAR(20) | sim | |
| complement | VARCHAR(120) | sim | |
| neighborhood | VARCHAR(120) | sim | |
| city | VARCHAR(120) | não | |
| state | CHAR(2) | não | UF, ex.: `SP` |
| postal_code | CHAR(8) | sim | CEP, só dígitos |
| latitude | DECIMAL(10,7) | não | `CHECK (latitude BETWEEN -90 AND 90)` |
| longitude | DECIMAL(10,7) | não | `CHECK (longitude BETWEEN -180 AND 180)` |
| location | POINT SRID 4326 | não | Coluna gerada `STORED` a partir de `POINT(longitude, latitude)`. `SPATIAL INDEX`. |
| google_place_id | VARCHAR(255) | sim | UQ. Opcional, só como referência para evitar duplicidade. |
| submitted_by_user_id | BIGINT UNSIGNED | sim | FK → users.id, `ON DELETE SET NULL`. Preenchido quando o ponto foi sugerido por um cidadão. |
| created_by_admin_id | BIGINT UNSIGNED | sim | FK → admins.id, `ON DELETE SET NULL`. Preenchido quando cadastrado pelo painel. |
| updated_by_admin_id | BIGINT UNSIGNED | sim | FK → admins.id, `ON DELETE SET NULL` |
| reviewed_by_admin_id | BIGINT UNSIGNED | sim | FK → admins.id, `ON DELETE SET NULL`. Último administrador que avaliou. |
| reviewed_at | DATETIME | sim | Data da última avaliação |
| deleted_at | DATETIME | sim | Soft delete |

Índices:
- `UQ(uuid)`, `UQ(google_place_id)`
- `SPATIAL IX(location)`: consultas de proximidade
- `IX(status, point_type)`
- `IX(status, created_at)`: fila de avaliação no painel
- `IX(submitted_by_user_id)`
- `IX(state, city)`: pesquisa administrativa

Regras de cadastro e avaliação:
- Ponto cadastrado **por cidadão** no app entra com `status = 'pending'`.
- Ponto cadastrado **por administrador** no painel entra direto como `active`.
- Transições permitidas (validadas na camada de serviço):
  - `pending` → `active` (aprovado) ou `rejected` (recusado)
  - `active` ↔ `inactive`
  - `rejected` é final.
- Ao avaliar, o administrador pode corrigir os dados (nome, endereço, posição no mapa, categorias) antes de aprovar.
- No app, só pontos `active` aparecem no mapa. O cidadão vê os próprios pontos pendentes e recusados, com o motivo.
- Duplicidade (ponto já existente) é recusada com o motivo "duplicado".
- Limite de sugestões por usuário por dia, definido em `app_settings`, contra spam.

Observação de implementação: a coluna `location` como gerada espacial deve ser validada na versão MySQL alvo antes da migration (ver seção 7).

#### `collection_point_schedules` — horário de funcionamento

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| collection_point_id | BIGINT UNSIGNED | não | FK → collection_points.id, `ON DELETE CASCADE` |
| weekday | TINYINT UNSIGNED | não | 0 = domingo … 6 = sábado. `CHECK (weekday BETWEEN 0 AND 6)` |
| opens_at | TIME | não | Início do intervalo |
| closes_at | TIME | não | Fim do intervalo. `CHECK (closes_at > opens_at)` |

Índices: `UQ(collection_point_id, weekday, opens_at)`, `IX(collection_point_id, weekday)`.

Regras:
- Cada linha é um intervalo. **Turno duplo** = duas linhas no mesmo dia (ex.: 08:00–12:00 e 14:00–18:00).
- Dia sem linhas = fechado nesse dia.
- Ponto sem nenhuma linha = horário **não informado** (o app exibe "Horário não informado", não "Fechado").
- Intervalos do mesmo dia não podem se sobrepor. Validado na camada de serviço, porque o MySQL não tem restrição de exclusão por faixa.
- Intervalos que passam da meia-noite não são suportados.

#### `collection_point_waste_categories` — pontos × categorias aceitas (N:N)

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| collection_point_id | BIGINT UNSIGNED | não | PK composta, FK → collection_points.id, `ON DELETE CASCADE` |
| waste_category_id | BIGINT UNSIGNED | não | PK composta, FK → waste_categories.id, `ON DELETE RESTRICT` |
| conditions | VARCHAR(255) | sim | Restrição do ponto. Ex.: "somente tampinhas", "apenas pilhas AA" |
| created_at | DATETIME | não | |

Índices: `PK(collection_point_id, waste_category_id)`, `IX(waste_category_id)`.
Consulta típica do app: filtrar pontos por categoria usa `IX(waste_category_id)` e, em seguida, a proximidade usa o índice espacial.

### 3.4 Avaliação e auditoria

#### `collection_point_reviews` — histórico de avaliação de pontos de coleta

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| collection_point_id | BIGINT UNSIGNED | não | FK → collection_points.id, `ON DELETE RESTRICT` |
| admin_id | BIGINT UNSIGNED | não | FK → admins.id, `ON DELETE RESTRICT` |
| previous_status | ENUM('pending','active','inactive','rejected') | sim | Nulo na criação |
| new_status | ENUM('pending','active','inactive','rejected') | não | |
| comment | TEXT | sim | Motivo. **Obrigatório para `rejected`** (é exibido ao cidadão que sugeriu). |
| created_at | DATETIME | não | |

Índices: `IX(collection_point_id, created_at)`, `IX(admin_id, created_at)`.
Regra: **append-only**. A aplicação não altera nem apaga registros. As FKs usam `RESTRICT` para impedir remoção acidental.

#### `admin_activity_logs` — histórico de atividades administrativas

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| admin_id | BIGINT UNSIGNED | sim | **Sem FK**: o log sobrevive à remoção do administrador |
| admin_email_snapshot | VARCHAR(190) | sim | Preserva a identificação do autor |
| action | VARCHAR(100) | não | Ex.: `collection_point.approved`, `admin.suspended` |
| entity_type | VARCHAR(100) | sim | Ex.: `collection_points` |
| entity_id | BIGINT UNSIGNED | sim | |
| changes | JSON | sim | Valores anterior/novo. **Campos sensíveis (senhas, tokens, segredos 2FA) são excluídos antes de gravar.** |
| ip_address | VARCHAR(45) | sim | Dado pessoal, sujeito a retenção |
| user_agent | VARCHAR(255) | sim | |
| created_at | DATETIME | não | |

Índices: `IX(admin_id, created_at)`, `IX(entity_type, entity_id)`, `IX(action)`, `IX(created_at)`.
Regra: append-only. Retenção na seção 7.1.

### 3.5 Conteúdos educativos

#### `content_categories` — categorias de conteúdos

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| name | VARCHAR(120) | não | |
| slug | VARCHAR(140) | não | UQ |
| description | TEXT | sim | |
| is_active | BOOLEAN | não | Default `true` |
| sort_order | SMALLINT UNSIGNED | não | Default 0 |
| deleted_at | DATETIME | sim | |

#### `educational_contents` — materiais educativos

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| uuid | CHAR(36) | não | UQ |
| content_category_id | BIGINT UNSIGNED | não | FK → content_categories.id, `ON DELETE RESTRICT` |
| created_by_admin_id | BIGINT UNSIGNED | sim | FK → admins.id, `ON DELETE SET NULL` |
| updated_by_admin_id | BIGINT UNSIGNED | sim | FK → admins.id, `ON DELETE SET NULL` |
| title | VARCHAR(200) | não | |
| slug | VARCHAR(220) | não | UQ |
| summary | VARCHAR(500) | sim | |
| body | MEDIUMTEXT | não | Conteúdo em Markdown, sanitizado na renderização |
| cover_storage_key | VARCHAR(500) | sim | Imagem de capa |
| source_reference | VARCHAR(500) | sim | Fonte científica ou normativa. Importante para afirmações sobre saúde. |
| reading_time_minutes | SMALLINT UNSIGNED | sim | |
| status | ENUM('draft','published','archived') | não | Default `draft` |
| published_at | DATETIME | sim | Obrigatório quando `status = published` (regra de serviço) |
| deleted_at | DATETIME | sim | |

Índices: `UQ(uuid)`, `UQ(slug)`, `IX(status, published_at)`, `IX(content_category_id, status)`, `FULLTEXT(title, summary, body)`.

Busca textual: `MATCH(title, summary, body) AGAINST(:termo IN NATURAL LANGUAGE MODE)`, sempre combinada com `status = 'published'`. O MySQL não tem lista de stopwords em português por padrão; se a relevância ficar ruim nos testes, configura-se uma lista própria (`innodb_ft_user_stopword_table`).

### 3.6 Configurações gerais

#### `app_settings` — configurações gerais do sistema

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| setting_key | VARCHAR(120) | não | PK. Ex.: `points.max_suggestions_per_day`, `map.default_search_radius_m` |
| value | JSON | não | Valor tipado pela aplicação |
| group | VARCHAR(60) | não | Agrupamento na tela |
| updated_by_admin_id | BIGINT UNSIGNED | sim | FK → admins.id, `ON DELETE SET NULL` |
| updated_at | DATETIME | não | |

Regra: **chaves de API (Google Maps, e-mail, storage) não ficam nesta tabela.** Ficam em variáveis de ambiente ou cofre de segredos.

---

## 4. Resumo de tabelas

| # | Tabela | Módulo | Papel |
|---|---|---|---|
| 1 | users | Usuários | Cidadãos do aplicativo |
| 2 | user_consents | Usuários / LGPD | Registro de aceite de termos e políticas |
| 3 | roles | Administração | Perfis administrativos |
| 4 | permissions | Administração | Permissões granulares |
| 5 | role_permissions | Administração | Concessão de permissões aos perfis |
| 6 | admins | Administração | Administradores do painel |
| 7 | waste_categories | Resíduos | Tipos de resíduos e orientação de descarte |
| 8 | collection_points | Pontos de coleta | Locais de descarte com geolocalização (cadastrados pelo painel ou sugeridos por cidadãos) |
| 9 | collection_point_schedules | Pontos de coleta | Horários de funcionamento (com turno duplo) |
| 10 | collection_point_waste_categories | Pontos de coleta | Quais resíduos cada ponto aceita |
| 11 | collection_point_reviews | Avaliação | Histórico de aprovação/recusa de pontos |
| 12 | admin_activity_logs | Auditoria | Ações dos administradores |
| 13 | content_categories | Conteúdos | Categorias de materiais educativos |
| 14 | educational_contents | Conteúdos | Materiais educativos |
| 15 | app_settings | Configurações | Parâmetros gerais do sistema |
| 16 | personal_access_tokens | Autenticação | Tokens Sanctum (padrão Laravel) |
| 17 | password_reset_tokens | Autenticação | Recuperação de senha (padrão Laravel) |

Além destas, o Laravel cria as tabelas técnicas padrão de fila (`jobs`, `failed_jobs`) e cache (`cache`) quando usadas. Não são parte do modelo de negócio.

---

## 5. Integridade e regras de negócio no banco

| Regra | Onde é aplicada |
|---|---|
| Coordenadas dentro de faixas válidas | `CHECK` em `collection_points` |
| Intervalo de horário válido e sem duplicidade | `CHECK (closes_at > opens_at)` + `UQ(collection_point_id, weekday, opens_at)`; sobreposição validada no serviço |
| Dia da semana entre 0 e 6 | `CHECK` |
| Categoria com vínculos não é apagada | `ON DELETE RESTRICT` em `collection_point_waste_categories` (usa soft delete na prática) |
| Histórico de avaliação não é apagado | `ON DELETE RESTRICT` em `collection_point_reviews` |
| Log de auditoria sobrevive à remoção do admin | Sem FK em `admin_activity_logs` |
| Ponto sugerido só aparece após aprovação | Status inicial `pending` + consultas públicas filtram `status = 'active'` |
| Transições de status de ponto | Camada de serviço (máquina de estados) + registro em `collection_point_reviews` |
| Recusa exige motivo | Regra de serviço |
| Publicação de conteúdo exige data | Regra de serviço em `educational_contents` |

Regra de exclusão de conta (LGPD):
1. Registrar o pedido de exclusão.
2. Substituir `name`, `email` e `phone` em `users` por valores anonimizados. Zerar `password` e revogar os tokens em `personal_access_tokens`.
3. Pontos sugeridos pelo usuário permanecem, com `submitted_by_user_id = NULL`. Pontos pendentes do usuário são recusados automaticamente.
4. Manter `user_consents` como prova do aceite, pelo prazo da seção 7.1.

---

## 6. Índices espaciais e consultas de proximidade

Estratégia para "pesquisa por localização":

1. **Filtro por bounding box** (usa o índice espacial):
   ```sql
   WHERE MBRContains(
     ST_SRID(ST_GeomFromText('POLYGON((...))'), 4326),
     location
   )
   ```
2. **Filtro por categoria** (usa `IX(waste_category_id)` da tabela pivô) e por `status = 'active'`.
3. **Ordenação por distância real** em metros:
   ```sql
   ORDER BY ST_Distance_Sphere(location, POINT(:lng, :lat)) LIMIT 50
   ```
   Atenção: `POINT` é sempre `(longitude, latitude)`.

Essa abordagem combina índice (rápido) com distância precisa, sem varrer a tabela inteira.

---

## 7. Pontos a validar antes da migration (Etapa 2)

- **Coluna espacial gerada:** confirmar, no MySQL alvo, que `POINT SRID 4326` aceita coluna `STORED` gerada e `SPATIAL INDEX`. Se não aceitar, a alternativa é preencher `location` pela aplicação, com trigger de sincronização.
- **Versão do MySQL:** 8.0.16+ é necessária para `CHECK` efetivo.

### 7.1 Política de retenção

| Dado | Retenção | Base |
|---|---|---|
| `admin_activity_logs` (registro da ação) | 5 anos | Trilha de auditoria administrativa |
| `admin_activity_logs.ip_address` e `user_agent` | 12 meses; depois, anonimizados (`NULL`) | Marco Civil da Internet (Lei 12.965/2014, art. 15) exige ao menos 6 meses de registros de acesso; 12 meses dá margem para investigação de incidentes |
| `user_consents` (incluindo IP) | Enquanto a conta existir + 5 anos após a exclusão | Prova do consentimento (LGPD, art. 8º, §2º) |
| `collection_point_reviews` | Enquanto o ponto existir | Não contém dados pessoais do cidadão |

Os prazos ficam em `app_settings` (ex.: `retention.admin_logs_ip_months`) e são aplicados por uma tarefa agendada do Laravel. São prazos recomendados; convém validá-los com o jurídico antes da produção.

### 7.2 Dados de exemplo

Como o projeto ainda está em teste, serão criados dados de exemplo, **sempre identificados como fictícios**:

| Seeder | Conteúdo | Ambiente |
|---|---|---|
| `EssentialSeeder` | Perfis, permissões e o super administrador inicial (e-mail e senha lidos do `.env`, nunca fixos no código) | Todos |
| `DemoSeeder` | Categorias de resíduos e de conteúdo, pontos de coleta (ativos e pendentes de avaliação), horários, usuários e conteúdos educativos de exemplo | **Bloqueado em produção** (o seeder aborta se `APP_ENV=production`) |

Identificação dos dados fictícios:
- Pontos de coleta e conteúdos com nome iniciado por `[EXEMPLO]`.
- Usuários e administradores de teste com e-mails no domínio `example.com` (reservado para testes, RFC 2606).
- Coordenadas em torno de um centro configurável no `.env` (`DEMO_MAP_CENTER_LAT` / `DEMO_MAP_CENTER_LNG`), com endereços genéricos.
- As categorias de resíduos usam nomes reais e usuais (Plástico, Vidro, Pilhas e baterias etc.). Os textos de orientação e riscos são marcados como "texto provisório — revisar" até serem validados.

Para limpar: `php artisan migrate:fresh --seed` recria o banco só com o `EssentialSeeder`.

---

## 8. Pendências

Nenhuma questão em aberto.
