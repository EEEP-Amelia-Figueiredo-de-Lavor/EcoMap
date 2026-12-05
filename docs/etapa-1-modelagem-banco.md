# EcoMap — Etapa 1: Modelagem do banco de dados (MySQL)

Status: **revisão 4 — aguardando aprovação final**. Nenhuma migration foi criada e nenhuma alteração foi feita no banco.

Escopo: modelagem relacional completa para os módulos do EcoMap: aplicativo Flutter (usado por cidadãos e administradores), API Laravel e integração com Google Maps. **Não existe painel web**: a administração é feita dentro do app.

### Decisões registradas

| # | Questão | Decisão |
|---|---|---|
| 1 | Idioma dos identificadores | Inglês, com **comentários em português** em todas as tabelas e colunas (`COMMENT` do MySQL) |
| 2 | Denúncias ambientais | **Módulo removido.** Não há tabelas de denúncias. |
| 3 | Perfis por administrador | **Um perfil** por administrador (`users.role_id`) |
| 4 | Turno duplo | **Suportado**: vários intervalos por dia (seção 3.3) |
| 5 | Subcategorias de resíduos | **Não haverá** |
| 6 | Retenção de logs e IPs | Definida na seção 7.1 |
| 7 | Busca textual | **Incluída** (`FULLTEXT` em conteúdos educativos) |
| 8 | Cadastro de pontos por cidadãos | **Permitido, com avaliação**: o ponto entra como pendente e só aparece no mapa após aprovação de um administrador (seção 3.3) |
| 9 | Dados de exemplo | **Serão criados**, identificados como fictícios (seção 7.2) |
| 10 | CPF | **Opcional**, usado no login "e-mail ou CPF" (definido pelo design do app). Guardado criptografado + hash (seção 3.1) |
| 11 | Painel web | **Não haverá** (revisão 4). A administração fica numa área do app. Administradores passam a ser usuários com perfil (`users.role_id`); a tabela `admins` saiu do modelo. Verificação de e-mail e recuperação de senha passam a usar código enviado por e-mail, digitado no app. |

---

## 1. Premissas e decisões técnicas

| Tema | Decisão | Motivo |
|---|---|---|
| SGBD | MySQL 8.0.16+ (InnoDB) | Necessário para índices espaciais (`SPATIAL INDEX`), `CHECK` constraints efetivas e funções `ST_*`. |
| Charset | `utf8mb4` / `utf8mb4_unicode_ci` | Suporte completo a acentos. |
| Tempo | Colunas `DATETIME` em UTC (não `TIMESTAMP`) | `TIMESTAMP` tem limite em 2038. A conversão para fuso horário fica na aplicação. |
| Chave primária | `id BIGINT UNSIGNED AUTO_INCREMENT` | Chave interna, eficiente para joins. |
| Identificador público | `uuid CHAR(36)` em entidades expostas pela API | Evita enumeração de registros (`/points/1`, `/points/2`…). A API nunca expõe o `id` interno. |
| Coordenadas | `latitude DECIMAL(10,7)` e `longitude DECIMAL(10,7)` + coluna espacial `location POINT SRID 4326` com `SPATIAL INDEX` | `DECIMAL(10,7)` tem precisão de ~1 cm. A coluna `POINT` permite consultas de proximidade eficientes (`ST_Distance_Sphere`, `MBRContains`). A coluna espacial é derivada (`STORED`) das duas anteriores, para manter consistência. |
| Nomes de tabelas e colunas | Inglês, `snake_case`, plural | Convenção do Laravel (Eloquent). Os valores de domínio (status etc.) também em inglês. |
| Comentários | Toda tabela e toda coluna recebe `COMMENT` em português, com a descrição da coluna "Observação" deste documento | O banco fica autoexplicativo em ferramentas como DBeaver ou phpMyAdmin. Nas migrations, via `->comment()`. |
| Enumerações | `ENUM` para domínios pequenos e estáveis (status, tipo) | Simples e validado pelo banco. Acrescentar valores exige migration. |
| Usuários e administradores | Uma única tabela `users`; administrador = usuário com `role_id` preenchido | Há um só app e um só login. Separar em duas tabelas exigiria dois fluxos de login no mesmo app. As exigências extras de segurança dos administradores (2FA, senha mais forte, sessão curta) são aplicadas a quem tem perfil. |
| Exclusão | `deleted_at` (soft delete) em entidades de negócio; tabelas de histórico são append-only | Preserva o histórico de avaliação. Dados pessoais são anonimizados no fluxo de exclusão de conta (LGPD). |
| Arquivos | Banco guarda apenas o **caminho/chave** da imagem; o arquivo fica em storage (disco/S3) | Evita blobs no MySQL e facilita cache e CDN. |
| Google Maps | Nenhuma tabela guarda dados do Google, exceto `google_place_id` (identificador opcional, para evitar duplicidade) | O EcoMap é a fonte de verdade. Chaves de API ficam em variáveis de ambiente, nunca no banco. |

---

## 2. Diagrama de relacionamentos

```mermaid
erDiagram
    roles ||--o{ users : "perfil administrativo (opcional)"
    roles ||--o{ role_permissions : "possui"
    permissions ||--o{ role_permissions : "concedida em"
    users ||--o{ user_consents : "aceita"
    users ||--o{ verification_codes : "recebe"
    users ||--o{ collection_points : "sugere / cadastra / avalia"
    users ||--o{ collection_point_reviews : "avalia"
    users ||--o{ educational_contents : "cria/edita"
    users ||--o{ app_settings : "altera"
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

#### `users` — cidadãos e administradores

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK, auto-incremento |
| uuid | CHAR(36) | não | UQ |
| role_id | BIGINT UNSIGNED | sim | FK → roles.id, `ON DELETE RESTRICT`. **Nulo = cidadão**; preenchido = administrador com aquele perfil. Um perfil por administrador. |
| name | VARCHAR(150) | não | Dado pessoal |
| email | VARCHAR(190) | não | UQ. Na anonimização, é substituído por hash. |
| email_verified_at | DATETIME | sim | |
| password | VARCHAR(255) | não | Hash argon2id/bcrypt. Nunca em texto puro. |
| must_change_password | BOOLEAN | não | Default `false`. Quando `true`, o app só permite trocar a senha (ex.: ao receber um perfil administrativo). |
| phone | VARCHAR(20) | sim | Dado pessoal, opcional |
| cpf_encrypted | TEXT | sim | CPF criptografado pela aplicação (cast `encrypted` do Laravel). Opcional. Dado pessoal. |
| cpf_hash | CHAR(64) | sim | UQ. HMAC-SHA256 do CPF normalizado (só dígitos) com chave própria (`CPF_HASH_KEY` no `.env`). Permite o login por CPF e a checagem de duplicidade sem guardar o CPF em texto puro. |
| two_factor_secret | TEXT | sim | Segredo TOTP, criptografado pela aplicação |
| two_factor_recovery_codes | TEXT | sim | Códigos de recuperação do 2FA, cada um com hash, guardados criptografados |
| two_factor_confirmed_at | DATETIME | sim | **2FA obrigatório para quem tem `role_id`.** Enquanto for nulo, o administrador só acessa a configuração do 2FA. Opcional para cidadãos. |
| status | ENUM('active','suspended') | não | Default `active` |
| last_login_at | DATETIME | sim | |
| deleted_at | DATETIME | sim | Soft delete |

Índices: `UQ(uuid)`, `UQ(email)`, `UQ(cpf_hash)`, `IX(role_id)`.

Regras do CPF:
- Opcional no cadastro. Quem informar pode entrar com "e-mail ou CPF" + senha.
- Validado pelos dígitos verificadores antes de gravar; armazenado só criptografado + hash.
- Nunca aparece em logs, em `admin_activity_logs.changes` ou em respostas da API. Na área administrativa, só mascarado (ex.: `***.456.789-**`).
- A finalidade (identificação e login) deve constar na política de privacidade.

Regras do perfil administrativo:
- Não existe cadastro de administrador: um usuário existente, ativo e com e-mail verificado **recebe** um perfil de outro administrador com a permissão `admins.manage`.
- Ao receber o perfil: `must_change_password = true` (a nova senha precisa seguir a regra de administradores), todos os tokens do usuário são revogados e o 2FA passa a ser exigido no próximo login.
- Ao perder o perfil: todos os tokens do usuário são revogados.
- O último usuário com perfil `is_system` não pode perder o perfil, ser suspenso nem excluir a conta.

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

#### `verification_codes` — códigos enviados por e-mail

Substitui os links de verificação e de redefinição de senha, que exigiriam páginas web.

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| user_id | BIGINT UNSIGNED | não | FK → users.id, `ON DELETE CASCADE` |
| purpose | ENUM('email_verification','password_reset') | não | Finalidade do código |
| code_hash | VARCHAR(255) | não | Hash do código de 6 dígitos. O código em si nunca é gravado. |
| attempts | TINYINT UNSIGNED | não | Default 0. Tentativas erradas. |
| expires_at | DATETIME | não | Validade de 15 minutos |
| used_at | DATETIME | sim | Preenchido quando o código é usado |

Índices: `IX(user_id, purpose, created_at)`.

Regras:
- Gerar um novo código invalida os anteriores da mesma finalidade.
- Após 5 tentativas erradas, o código é invalidado.
- Reenvio limitado a 1 por minuto e 5 por hora por usuário.
- A solicitação de redefinição de senha responde sempre com a mesma mensagem, exista ou não a conta.
- Códigos usados ou expirados são apagados por tarefa agendada após 7 dias.

#### `personal_access_tokens` — tokens de acesso do app

Tabela padrão do Laravel Sanctum. Um token por aparelho, com `name` (nome do aparelho), `abilities`, `last_used_at` e `expires_at`. Permite listar e encerrar os aparelhos conectados no Perfil.

Regras de expiração:
- Cidadão: 30 dias.
- Administrador: 8 horas, e inativação após 30 minutos sem uso (verificado por `last_used_at` a cada requisição).

### 3.2 Perfis e permissões

#### `roles` — perfis administrativos

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| name | VARCHAR(80) | não | UQ. Ex.: "Super administrador", "Moderador" |
| description | VARCHAR(255) | sim | |
| is_system | BOOLEAN | não | Perfis protegidos não podem ser excluídos nem ter permissões removidas pelo app |

#### `permissions` — permissões granulares

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| slug | VARCHAR(120) | não | UQ. Ex.: `collection_points.review`, `collection_points.update`, `admins.manage` |
| group | VARCHAR(60) | não | Agrupamento na tela de permissões |
| description | VARCHAR(255) | sim | |

#### `role_permissions` — pivô

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| role_id | BIGINT UNSIGNED | não | PK composta, FK → roles.id, `ON DELETE CASCADE` |
| permission_id | BIGINT UNSIGNED | não | PK composta, FK → permissions.id, `ON DELETE CASCADE` |

### 3.3 Categorias de resíduos e pontos de coleta

#### `waste_categories` — categorias de resíduos

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| uuid | CHAR(36) | não | UQ |
| name | VARCHAR(120) | não | Ex.: Papel, Eletrônicos e recarregáveis |
| slug | VARCHAR(140) | não | UQ |
| description | TEXT | sim | |
| disposal_guidance | TEXT | sim | Orientação de descarte correto |
| health_risk_notes | TEXT | sim | Riscos à saúde e ao meio ambiente |
| hazard_level | ENUM('none','low','medium','high') | não | Nível de periculosidade |
| color_hex | CHAR(7) | não | Cor da categoria no app (padrão CONAMA 275/2001), ex.: `#0596FF` |
| icon_key | VARCHAR(60) | não | Chave do ícone no app |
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
| description | TEXT | sim | Inclui o texto sobre o que o local aceita (tela "Tipos aceitos") |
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
| state | CHAR(2) | não | UF, ex.: `CE` |
| postal_code | CHAR(8) | sim | CEP, só dígitos |
| latitude | DECIMAL(10,7) | não | `CHECK (latitude BETWEEN -90 AND 90)` |
| longitude | DECIMAL(10,7) | não | `CHECK (longitude BETWEEN -180 AND 180)` |
| location | POINT SRID 4326 | não | Coluna gerada `STORED` a partir de `POINT(longitude, latitude)`. `SPATIAL INDEX`. |
| google_place_id | VARCHAR(255) | sim | UQ. Opcional, só como referência para evitar duplicidade. |
| submitted_by_user_id | BIGINT UNSIGNED | sim | FK → users.id, `ON DELETE SET NULL`. Cidadão que sugeriu o ponto. |
| created_by_user_id | BIGINT UNSIGNED | sim | FK → users.id, `ON DELETE SET NULL`. Administrador que cadastrou o ponto diretamente. |
| updated_by_user_id | BIGINT UNSIGNED | sim | FK → users.id, `ON DELETE SET NULL`. Último administrador que editou. |
| reviewed_by_user_id | BIGINT UNSIGNED | sim | FK → users.id, `ON DELETE SET NULL`. Último administrador que avaliou. |
| reviewed_at | DATETIME | sim | Data da última avaliação |
| deleted_at | DATETIME | sim | Soft delete |

Índices:
- `UQ(uuid)`, `UQ(google_place_id)`
- `SPATIAL IX(location)`: consultas de proximidade
- `IX(status, point_type)`
- `IX(status, created_at)`: fila de aprovação
- `IX(submitted_by_user_id)`
- `IX(state, city)`: pesquisa administrativa

Regras de cadastro e avaliação:
- Ponto sugerido **por cidadão** entra com `status = 'pending'`.
- Ponto cadastrado **por administrador** na área administrativa entra direto como `active`.
- Transições permitidas (validadas na camada de serviço):
  - `pending` → `active` (aprovado) ou `rejected` (recusado)
  - `active` ↔ `inactive`
  - `rejected` é final.
- Ao avaliar, o administrador pode corrigir os dados (nome, endereço, posição no mapa, categorias, horários) antes de aprovar.
- No mapa, só pontos `active` aparecem. O cidadão vê os próprios pontos pendentes e recusados, com o motivo.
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
| reviewer_user_id | BIGINT UNSIGNED | não | FK → users.id, `ON DELETE RESTRICT`. Administrador que avaliou. |
| previous_status | ENUM('pending','active','inactive','rejected') | sim | Nulo na criação |
| new_status | ENUM('pending','active','inactive','rejected') | não | |
| reason_code | ENUM('duplicate','not_found','wrong_categories','insufficient_info','other') | sim | Motivo padronizado da recusa. Obrigatório quando `new_status = 'rejected'`. Permite estatísticas. |
| duplicate_of_collection_point_id | BIGINT UNSIGNED | sim | FK → collection_points.id, `ON DELETE SET NULL`. Ponto já existente, quando `reason_code = 'duplicate'`. |
| comment | TEXT | sim | Explicação para o cidadão. **Obrigatório para `rejected`** (é exibido a quem sugeriu). |
| created_at | DATETIME | não | |

Índices: `IX(collection_point_id, created_at)`, `IX(reviewer_user_id, created_at)`.
Regra: **append-only**. A aplicação não altera nem apaga registros. As FKs usam `RESTRICT` para impedir remoção acidental (usuários são anonimizados, nunca apagados fisicamente).

#### `admin_activity_logs` — histórico de atividades administrativas

| Campo | Tipo | Nulo | Observação |
|---|---|---|---|
| id | BIGINT UNSIGNED | não | PK |
| user_id | BIGINT UNSIGNED | sim | Administrador que agiu. **Sem FK**: o log sobrevive a qualquer alteração no usuário. |
| user_email_snapshot | VARCHAR(190) | sim | Preserva a identificação do autor |
| action | VARCHAR(100) | não | Ex.: `collection_point.approved`, `user.role_granted`, `auth.login_failed` |
| entity_type | VARCHAR(100) | sim | Ex.: `collection_points` |
| entity_id | BIGINT UNSIGNED | sim | |
| changes | JSON | sim | Valores anterior/novo. **Campos sensíveis (senhas, tokens, segredos 2FA, CPF) são excluídos antes de gravar.** |
| ip_address | VARCHAR(45) | sim | Dado pessoal, sujeito a retenção |
| user_agent | VARCHAR(255) | sim | Aparelho e versão do app |
| created_at | DATETIME | não | |

Índices: `IX(user_id, created_at)`, `IX(entity_type, entity_id)`, `IX(action)`, `IX(created_at)`.
Regra: append-only. Registra as ações de quem tem perfil administrativo e os eventos de autenticação desses usuários. Retenção na seção 7.1.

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
| created_by_user_id | BIGINT UNSIGNED | sim | FK → users.id, `ON DELETE SET NULL` |
| updated_by_user_id | BIGINT UNSIGNED | sim | FK → users.id, `ON DELETE SET NULL` |
| title | VARCHAR(200) | não | |
| slug | VARCHAR(220) | não | UQ |
| summary | VARCHAR(500) | sim | |
| body | MEDIUMTEXT | não | Conteúdo em Markdown, renderizado no app sem HTML bruto |
| cover_storage_key | VARCHAR(500) | sim | Imagem de capa |
| source_reference | VARCHAR(500) | sim | Fonte científica ou normativa. Obrigatória para publicar. |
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
| setting_key | VARCHAR(120) | não | PK. Ex.: `points.max_suggestions_per_day`, `map.default_search_radius_m`, `legal.terms_of_use` |
| value | JSON | não | Valor tipado pela aplicação |
| group | VARCHAR(60) | não | Agrupamento na tela |
| updated_by_user_id | BIGINT UNSIGNED | sim | FK → users.id, `ON DELETE SET NULL` |
| updated_at | DATETIME | não | |

Regras:
- Os textos dos Termos de uso e da Política de privacidade ficam aqui (`legal.terms_of_use`, `legal.privacy_policy`, com `version` e `body`), exibidos no app. A versão é a mesma registrada em `user_consents.document_version`.
- **Chaves de API (Google Maps, e-mail, storage) não ficam nesta tabela.** Ficam em variáveis de ambiente ou cofre de segredos.

---

## 4. Resumo de tabelas

| # | Tabela | Módulo | Papel |
|---|---|---|---|
| 1 | users | Usuários | Cidadãos e administradores (com perfil) |
| 2 | user_consents | Usuários / LGPD | Registro de aceite de termos e políticas |
| 3 | verification_codes | Autenticação | Códigos de verificação de e-mail e de redefinição de senha |
| 4 | personal_access_tokens | Autenticação | Tokens Sanctum, um por aparelho (padrão Laravel) |
| 5 | roles | Administração | Perfis administrativos |
| 6 | permissions | Administração | Permissões granulares |
| 7 | role_permissions | Administração | Concessão de permissões aos perfis |
| 8 | waste_categories | Resíduos | Tipos de resíduos e orientação de descarte |
| 9 | collection_points | Pontos de coleta | Locais de descarte com geolocalização (cadastrados por administradores ou sugeridos por cidadãos) |
| 10 | collection_point_schedules | Pontos de coleta | Horários de funcionamento (com turno duplo) |
| 11 | collection_point_waste_categories | Pontos de coleta | Quais resíduos cada ponto aceita |
| 12 | collection_point_reviews | Avaliação | Histórico de aprovação/recusa de pontos |
| 13 | admin_activity_logs | Auditoria | Ações e eventos de autenticação dos administradores |
| 14 | content_categories | Conteúdos | Categorias de materiais educativos |
| 15 | educational_contents | Conteúdos | Materiais educativos |
| 16 | app_settings | Configurações | Parâmetros gerais e textos legais |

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
| Log de auditoria independente do usuário | Sem FK em `admin_activity_logs` |
| Ponto sugerido só aparece após aprovação | Status inicial `pending` + consultas públicas filtram `status = 'active'` |
| Transições de status de ponto | Camada de serviço (máquina de estados) + registro em `collection_point_reviews` |
| Recusa exige motivo e explicação | Regra de serviço (`reason_code` e `comment`) |
| Administrador exige 2FA | Middleware: usuário com `role_id` e sem `two_factor_confirmed_at` só acessa a configuração do 2FA |
| Último super administrador protegido | Regra de serviço |
| Publicação de conteúdo exige data e fonte | Regra de serviço em `educational_contents` |

Regra de exclusão de conta (LGPD):
1. Registrar o pedido de exclusão.
2. Substituir `name`, `email` e `phone` em `users` por valores anonimizados, apagar o CPF (`cpf_encrypted` e `cpf_hash` = `NULL`) e os dados do 2FA, invalidar a senha, remover o perfil administrativo e revogar todos os tokens.
3. Pontos sugeridos pelo usuário permanecem, com `submitted_by_user_id = NULL`. Sugestões pendentes do usuário são recusadas automaticamente.
4. Manter `user_consents` como prova do aceite, pelo prazo da seção 7.1.
5. O último usuário com perfil `is_system` não pode excluir a conta.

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

A mesma consulta, sem o filtro de status e com raio de 200 m, alimenta a detecção de duplicidade na tela de aprovação.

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
| `verification_codes` | 7 dias após uso ou expiração | Sem utilidade depois disso |
| `collection_point_reviews` | Enquanto o ponto existir | Não contém dados pessoais do cidadão |

Os prazos ficam em `app_settings` (ex.: `retention.admin_logs_ip_months`) e são aplicados por uma tarefa agendada do Laravel. São prazos recomendados; convém validá-los com o jurídico antes da produção.

### 7.2 Dados de exemplo

Como o projeto ainda está em teste, serão criados dados de exemplo, **sempre identificados como fictícios**:

| Seeder | Conteúdo | Ambiente |
|---|---|---|
| `EssentialSeeder` | Perfis, permissões, o primeiro super administrador (e-mail e senha lidos do `.env`, nunca fixos no código; 2FA configurado no primeiro login), as 7 categorias de resíduos do design e os textos legais iniciais marcados como provisórios | Todos |
| `DemoSeeder` | Categorias de conteúdo, pontos de coleta (ativos e pendentes de avaliação), horários, usuários (cidadãos e um moderador) e conteúdos educativos de exemplo | **Bloqueado em produção** (o seeder aborta se `APP_ENV=production`) |

Identificação dos dados fictícios:
- Pontos de coleta e conteúdos com nome iniciado por `[EXEMPLO]`.
- Usuários de teste com e-mails no domínio `example.com` (reservado para testes, RFC 2606).
- Coordenadas em torno de um centro configurável no `.env` (`DEMO_MAP_CENTER_LAT` / `DEMO_MAP_CENTER_LNG`), com endereços genéricos.
- As categorias de resíduos são as 7 do design do app, com nome, `slug`, `color_hex` e `icon_key` definidos em `docs/design/README.md` (seção 2.2). Os textos de orientação e riscos são marcados como "texto provisório — revisar" até serem validados.
- Nunca usar como exemplo os estabelecimentos, endereços ou telefones que aparecem nas telas do design: são capturas ilustrativas do Google Maps.

Para limpar: `php artisan migrate:fresh --seed` recria o banco só com o `EssentialSeeder`.

---

## 8. Pendências

Nenhuma questão em aberto.
