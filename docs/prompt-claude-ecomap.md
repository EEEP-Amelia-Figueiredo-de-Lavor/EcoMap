# EcoMap — Especificação completa e planos de desenvolvimento

Você vai desenvolver o **EcoMap**, um projeto social composto por um aplicativo mobile em Flutter e um backend em Laravel com API REST. **Não existe painel web**: cidadãos e administradores usam o mesmo app, e a administração fica numa área do app visível só para administradores. Este documento descreve o produto, as regras, a arquitetura, o banco de dados, a segurança, o fluxo de trabalho com Git e os planos de execução, em ordem. Leia tudo antes de começar.

---

## 1. O produto

O EcoMap promove sustentabilidade, educação ambiental e descarte correto de resíduos sólidos. Ele:

1. **Conecta cidadãos a pontos de coleta adequados**: o usuário escolhe o tipo de resíduo que quer descartar e vê no mapa os locais que o aceitam, com endereço, horário de funcionamento e condições.
2. **Permite que cidadãos sugiram novos pontos de coleta**: a sugestão entra como pendente e só aparece no mapa depois de aprovada por um administrador, na área administrativa do app.
3. **Disponibiliza conteúdos educativos** sobre impactos ambientais dos resíduos e riscos à saúde humana.

O EcoMap **não** tem módulo de denúncias ambientais nem painel web. Não crie nada relacionado a eles.

### 1.1 Componentes

| Componente | Pasta | Tecnologia | Público |
|---|---|---|---|
| Aplicativo | `mobile/` | Flutter + Dart, gerado para **Android (APK)** e **Windows (EXE)** | Cidadãos e administradores |
| API REST | `backend/` | PHP 8.3 + Laravel (versão estável atual), **somente API**, sem telas web | App |
| Banco de dados | — | MySQL 8.0.16 ou superior | — |

### 1.2 Funcionalidades do aplicativo (todos os usuários)

- Cadastro, login por **e-mail ou CPF** e senha, logout. O CPF é opcional no cadastro, validado pelos dígitos verificadores; quem informar pode usá-lo para entrar.
- **Verificação de e-mail e redefinição de senha por código de 6 dígitos** enviado por e-mail e digitado no app. Não há links para páginas web.
- Aceite dos termos de uso e da política de privacidade no cadastro, com os textos exibidos no app e a versão registrada.
- Fluxo principal, conforme o design (`docs/design/README.md`):
  1. **Início:** mapa centrado na localização do usuário, saudação e botão "Descartar agora".
  2. **Escolha seu lixo:** lista das categorias de resíduo, cada uma com sua cor e ícone; o usuário escolhe uma.
  3. **Pontos de coleta:** mapa (Google Maps) com os pontos ativos que aceitam a categoria, marcadores na cor da categoria, carregados conforme a área visível. Também é possível buscar por um endereço (Places Autocomplete).
  4. **Detalhes do ponto:** painel com nome, endereço, situação "Aberto/Fechado · Fecha às HH:MM" calculada dos horários (com turno duplo), site e telefone.
  5. **Tipos aceitos:** categorias aceitas pelo ponto, com suas condições e a descrição do ponto, com busca local.
- Guia da categoria: orientações de descarte e riscos à saúde.
- Sugestão de novo ponto de coleta (com seleção da posição no mapa) e acompanhamento do status das próprias sugestões, incluindo o motivo de recusa.
- Conteúdos educativos: listagem por categoria, busca textual e leitura.
- **Perfil:** editar dados; **Segurança** (alterar senha, aparelhos conectados com opção de desconectar, verificação em duas etapas); minhas sugestões; privacidade e dados (o que o EcoMap guarda, consentimentos); sair; **excluir a conta** (LGPD).

### 1.3 Área administrativa (dentro do app)

Acessada pelo item "Área administrativa" do Perfil, visível só para usuários com perfil administrativo; cada seção aparece conforme as permissões do perfil.

- Entrada com **2FA obrigatório**, sessão curta e reautenticação em ações sensíveis (seção 5.3).
- Início da área com indicadores: sugestões aguardando aprovação, usuários, pontos ativos, conteúdos publicados.
- **Aprovações (tela de aprovação de pontos sugeridos):** fila de pendentes, revisão com mapa e pontos próximos (detecção de duplicidade), aprovar com ou sem correções, recusar com motivo padronizado e explicação ao cidadão, marcar como duplicado. Especificada em `docs/design/README.md`, seção 8.3.
- Pontos de coleta: cadastrar e editar, **selecionando a localização diretamente no mapa** ou por endereço; ativar/desativar.
- Categorias de resíduos e categorias de conteúdo.
- Conteúdos educativos (rascunho, publicado, arquivado), com editor Markdown.
- Usuários: listar, filtrar, ver, suspender e reativar.
- Administradores e perfis: dar perfil administrativo a um usuário existente, remover perfil, desconectar aparelhos de um administrador, editar permissões dos perfis.
- Histórico de atividades administrativas.
- Configurações gerais (tabela `app_settings`), incluindo os textos legais.
- Estatísticas: pontos por categoria e por cidade, sugestões e motivos de recusa.

### 1.4 Google Maps

O Google Maps é **apenas ferramenta de visualização e interação geográfica**. Pontos de coleta e todos os demais dados são armazenados e administrados pelo próprio EcoMap, no MySQL, via Laravel. Nunca use o Google como fonte de dados dos pontos.

Fluxo do mapa no app:
1. O usuário abre o mapa e escolhe a categoria de resíduo.
2. O app pede à API os pontos compatíveis, enviando a área visível (bounding box) ou a posição e o raio.
3. O Laravel consulta o MySQL usando o índice espacial e devolve os pontos ativos.
4. O app desenha os marcadores; ao tocar num marcador, exibe os detalhes.

APIs usadas:
- **Android:** Maps SDK for Android, via `google_maps_flutter`.
- **Windows:** o `google_maps_flutter` **não suporta Windows**. No Windows, o mapa usa a **Maps JavaScript API** dentro de um WebView2 (pacote `webview_windows`), carregando uma página de mapa mínima servida pelo backend num endereço fixo (ex.: `/map-embed`), que não é uma tela do sistema, só o mapa. O app e essa página trocam mensagens (posição, marcadores, toques) por JavaScript. Os dois mapas ficam atrás de uma mesma interface no app (ex.: `EcoMapView`), para as telas não dependerem da plataforma.
- **Places API** (autocomplete de endereço) e **Geocoding API** (endereço ↔ coordenadas, inclusive a geocodificação reversa da sugestão de ponto): **chamadas só pelo backend**, que expõe o resultado ao app com limite de requisições. Assim o comportamento é igual nas duas plataformas e a chave fica no servidor.

Chaves de API:
- Uma chave por uso, cada uma com restrição própria: Android (nome do pacote + SHA-1), Windows/Maps JavaScript API (restrição por HTTP referrer ao domínio do backend) e servidor (restrição por IP, só Places e Geocoding).
- Cada chave habilitada somente para as APIs que usa, com cota máxima e alerta de uso no Google Cloud.
- Nunca versionadas: ficam no `.env` do backend e, no app, em `--dart-define`/arquivos locais ignorados pelo Git (`local.properties`).

### 1.5 Entregáveis finais

Todo projeto final gera dois instaladores, com a mesma versão (ex.: `1.0.0`):

| Arquivo | Plataforma | Como é gerado |
|---|---|---|
| `EcoMap-<versão>.apk` | Android | `flutter build apk --release --obfuscate --split-debug-info=build/symbols`, APK universal, **assinado** com a chave de release do projeto |
| `EcoMap-Setup-<versão>.exe` | Windows 10/11 (64 bits) | `flutter build windows --release`, empacotado num instalador único com **Inno Setup** (atalho no menu Iniciar e na área de trabalho, desinstalador, ícone da logo) |

Regras:
- **Chave de assinatura do Android** (keystore) nunca no repositório: fica nos Secrets do GitHub (em base64) e numa cópia segura com o responsável. Perder a chave impede atualizar o app.
- **Assinatura do EXE:** sem certificado de assinatura de código, o Windows mostra o aviso do SmartScreen ao instalar. Documentar isso para os usuários; assinar quando houver certificado.
- **Geração automática:** um workflow `.github/workflows/release.yml`, disparado ao criar uma tag `v*` (ex.: `v1.0.0`), gera o APK (runner Ubuntu) e o EXE (runner Windows) e os publica numa Release do GitHub, com as notas da versão.
- O APK e o EXE de produção apontam para a API de produção (`API_BASE_URL` definido no build), nunca para ambiente local.

---

## 2. Repositório e fluxo de trabalho com Git

### 2.1 Repositório

Repositório oficial: **https://github.com/Vicente-crlt/EcoMap**

```bash
git clone https://github.com/Vicente-crlt/EcoMap.git
cd EcoMap
git config core.hooksPath .githooks
```

O último comando é obrigatório: ativa os hooks que validam mensagens de commit e bloqueiam push direto na `main`.

Estrutura (monorepo):

```
EcoMap/
├── .github/
│   ├── workflows/ci.yml          # build, lint e testes (backend e mobile)
│   ├── workflows/pr-lint.yml     # valida branch, título do PR e vínculo com issue
│   ├── workflows/deploy.yml      # deploy automático do backend após merge
│   └── pull_request_template.md
├── .githooks/                    # commit-msg e pre-push
├── backend/                      # Laravel, somente API — a criar
├── mobile/                       # Flutter — a criar
├── docs/
│   ├── design/                        # design oficial: telas, logo, assets e especificação
│   ├── etapa-1-modelagem-banco.md     # modelagem do banco (fonte de verdade)
│   └── fluxo-de-desenvolvimento.md    # fluxo de PR, revisão e deploy
├── scripts/                      # deploy e configuração do GitHub
└── README.md
```

Antes de começar, leia `docs/etapa-1-modelagem-banco.md`, `docs/fluxo-de-desenvolvimento.md` e `docs/design/README.md`, e veja as telas em `docs/design/telas/`.

### 2.2 Regras de Git (obrigatórias)

1. **Nunca faça commit nem push na `main`.** Todo trabalho é feito em branch dedicada, criada a partir da `main` atualizada.
2. **Nome da branch:** `<tipo>/<descricao-curta>` em minúsculas com hífens. Tipos: `feat`, `fix`, `refactor`, `docs`, `test`, `ci`, `build`, `chore`, `perf`, `style`, `revert`. Ex.: `feat/collection-points-api`.
3. **Commits em Conventional Commits:** `<tipo>(<escopo>): <descrição>`, descrição em português, no imperativo, minúsculas, até 90 caracteres. Ex.: `feat(points): implementa busca por proximidade`. Escopos sugeridos: `db`, `auth`, `admin`, `points`, `categories`, `content`, `map`, `api`, `app`, `ci`.
4. **Commits pequenos e coerentes**, cada um com uma mudança lógica. Adicione arquivos explicitamente; nunca versione `.env`, chaves, `vendor/`, `build/` ou arquivos gerados.
5. **Pull Request** para a `main` ao concluir cada entrega, preenchendo o template: descrição, tipo de mudança, como foi testado e **vínculo com a issue** (`Closes #N`). O título do PR segue Conventional Commits, pois vira o commit na `main` (Squash and Merge).
6. **O merge exige** CI verde e conversas resolvidas, e é feito pelo **responsável pelo projeto**, que revisa e aceita o PR. Você não faz merge: abre o PR e aguarda o aceite.
7. **Proibido:** `--no-verify`, `push --force` em branches compartilhadas, desativar checks, alterar a proteção da branch.
8. Antes de abrir o PR, rode localmente os mesmos comandos do CI (seção 2.3) e só abra o PR se passarem.

### 2.3 O que o CI exige

Todo código precisa passar nestes comandos, que o GitHub Actions executa em cada push:

| Componente | Comandos |
|---|---|
| Backend | `composer install`, `composer audit`, `vendor/bin/pint --test`, `php artisan test` (em MySQL 8, não SQLite) |
| Mobile | `flutter pub get`, `dart format --output=none --set-exit-if-changed .`, `flutter analyze`, `flutter test`, `flutter build apk --debug` |

Ao criar o app (Plano 4), acrescente ao `ci.yml` um job em `windows-latest` que roda `flutter build windows --release`, para garantir em todo PR que o EXE continua compilando; inclua-o nos resultados consolidados pelo job `ci-ok`.

O deploy do backend roda automaticamente após o merge na `main`, via SSH (`scripts/deploy-backend.sh`), e fica desligado até a variável `DEPLOY_ENABLED` ser ativada no GitHub.

---

## 3. Banco de dados

A modelagem completa está em `docs/etapa-1-modelagem-banco.md` e é a **fonte de verdade**: campos, tipos, índices e regras. Este resumo não a substitui.

### 3.1 Convenções

- MySQL 8.0.16+, InnoDB, `utf8mb4` / `utf8mb4_unicode_ci`.
- Nomes de tabelas e colunas em **inglês**, `snake_case`, plural (convenção do Laravel).
- **Toda tabela e toda coluna com `COMMENT` em português** (`->comment()` nas migrations).
- `id BIGINT UNSIGNED` interno + `uuid CHAR(36)` público nas entidades expostas. A API nunca expõe o `id`.
- Datas em `DATETIME`, sempre em UTC; exibição em `America/Sao_Paulo`.
- Soft delete (`deleted_at`) nas entidades de negócio; tabelas de histórico são append-only.
- Status como `ENUM` no banco e como PHP backed enums na aplicação.
- Coordenadas: `latitude DECIMAL(10,7)`, `longitude DECIMAL(10,7)` e coluna `location POINT SRID 4326` gerada (`STORED`) a partir delas, com `SPATIAL INDEX`. Atenção: `POINT(longitude, latitude)`. Se o MySQL alvo não aceitar coluna espacial gerada, preencha `location` pela aplicação/trigger e documente.
- Arquivos (imagens) ficam em storage; o banco guarda só o caminho.
- Nenhuma chave de API fica no banco.

### 3.2 Tabelas

| Tabela | Papel e regras principais |
|---|---|
| `users` | Cidadãos **e administradores**. `role_id` nulo = cidadão; preenchido = administrador com aquele perfil (um por pessoa). `name`, `email` (único), `password` (hash), `must_change_password`, `phone`, CPF opcional (`cpf_encrypted` criptografado + `cpf_hash` HMAC único, para login), 2FA (`two_factor_secret` e `two_factor_recovery_codes` criptografados, `two_factor_confirmed_at`), `status` (`active`, `suspended`), `email_verified_at`, `last_login_at`. |
| `user_consents` | Aceites LGPD: `consent_type` (`terms_of_use`, `privacy_policy`, `location`, `communications`), `document_version`, `granted_at`, `revoked_at`, `ip_address`. Nunca apagados. |
| `verification_codes` | Códigos de 6 dígitos por e-mail: `purpose` (`email_verification`, `password_reset`), `code_hash`, `attempts`, `expires_at` (15 min), `used_at`. |
| `personal_access_tokens` | Tokens Sanctum, um por aparelho (`name`, `abilities`, `last_used_at`, `expires_at`). |
| `roles` | Perfis administrativos. `is_system` protege perfis críticos. |
| `permissions` | Permissões granulares por `slug` (ex.: `collection_points.review`, `admins.manage`). |
| `role_permissions` | Pivô perfil × permissão. |
| `waste_categories` | Categorias de resíduos, **sem subcategorias**. Orientação de descarte, riscos à saúde, `hazard_level`, `color_hex` e `icon_key`. |
| `collection_points` | Pontos de coleta: tipo, endereço, contato, coordenadas, `google_place_id` opcional. `status`: `pending`, `active`, `inactive`, `rejected`. `submitted_by_user_id` (cidadão que sugeriu), `created_by_user_id`, `updated_by_user_id`, `reviewed_by_user_id`, `reviewed_at`. |
| `collection_point_schedules` | Horários: uma linha por intervalo (`weekday` 0–6, `opens_at`, `closes_at`). **Turno duplo** = duas linhas no dia. Dia sem linha = fechado; ponto sem nenhuma linha = horário não informado. Sem sobreposição (validado no serviço). |
| `collection_point_waste_categories` | N:N ponto × categoria, com `conditions` (ex.: "somente tampinhas"). |
| `collection_point_reviews` | Histórico append-only das avaliações: status anterior/novo, `reviewer_user_id`, `reason_code` (`duplicate`, `not_found`, `wrong_categories`, `insufficient_info`, `other`), `duplicate_of_collection_point_id`, `comment` (obrigatório na recusa, exibido ao cidadão). |
| `admin_activity_logs` | Auditoria das ações e dos eventos de login dos administradores, sem FK (sobrevive a mudanças no usuário), com `user_email_snapshot` e sem dados sensíveis no JSON `changes`. |
| `content_categories` | Categorias de conteúdo educativo. |
| `educational_contents` | Conteúdos: título, slug, resumo, corpo em Markdown, fonte (obrigatória para publicar), `status` (`draft`, `published`, `archived`), `published_at`. `FULLTEXT(title, summary, body)`. |
| `app_settings` | Configurações gerais (chave/valor JSON): limites, raio padrão de busca, prazos de retenção e textos legais com versão. |

### 3.3 Regras de negócio do banco

- **Pontos sugeridos por cidadãos** entram como `pending`; cadastrados por administradores entram `active`. Transições: `pending → active | rejected`, `active ↔ inactive`; `rejected` é final. Toda transição grava `collection_point_reviews` e `admin_activity_logs`. Consultas públicas só retornam `active`.
- **Limite de sugestões por usuário por dia**, configurável em `app_settings`. Sugerir exige e-mail verificado.
- **Perfil administrativo:** não há cadastro de administrador. Um administrador com `admins.manage` dá um perfil a um usuário existente, ativo e com e-mail verificado. Ao receber o perfil: `must_change_password = true`, tokens revogados e 2FA exigido no próximo login. Ao perder o perfil: tokens revogados. O último usuário com perfil `is_system` não pode perder o perfil, ser suspenso nem excluir a conta.
- **Exclusão de conta (LGPD):** anonimizar `name`, `email` e `phone`, apagar o CPF e os dados de 2FA, invalidar a senha, remover o perfil administrativo e revogar os tokens; pontos sugeridos permanecem com `submitted_by_user_id = NULL`; sugestões pendentes são recusadas automaticamente; `user_consents` é mantido como prova.
- **Retenção:** logs administrativos por 5 anos; `ip_address` e `user_agent` dos logs anonimizados após 12 meses; consentimentos enquanto a conta existir + 5 anos; códigos de verificação apagados 7 dias após uso ou expiração. Prazos em `app_settings`, aplicados por tarefa agendada.
- **Consulta de proximidade:** filtrar por bounding box com `MBRContains` (usa o índice espacial), filtrar por categoria e `status = 'active'`, ordenar por `ST_Distance_Sphere`. A detecção de duplicidade na aprovação usa a mesma consulta, com raio de 200 m.

### 3.4 Dados de exemplo

O projeto está em fase de testes; use dados de exemplo **sempre identificados como fictícios**:

- `EssentialSeeder` (todos os ambientes): perfis, permissões, o primeiro super administrador (e-mail e senha lidos do `.env`; 2FA configurado no primeiro login), as 7 categorias de resíduos do design e os textos legais iniciais marcados como provisórios.
- `DemoSeeder` (**aborta se `APP_ENV=production`**): categorias de conteúdo, pontos (ativos e pendentes), horários, usuários (cidadãos e um moderador) e conteúdos de exemplo.
  - Pontos e conteúdos com nome iniciado por `[EXEMPLO]`.
  - E-mails no domínio `example.com`.
  - Coordenadas em torno de `DEMO_MAP_CENTER_LAT`/`DEMO_MAP_CENTER_LNG` do `.env`.
- As 7 categorias, com nome, `slug`, `color_hex` e `icon_key` exatamente como na tabela de `docs/design/README.md` (seção 2.2): Papel, Metal, Vidro, Plástico e derivados, Eletrônicos e recarregáveis, Matéria orgânica e Madeira. Textos de orientação e riscos marcados "texto provisório — revisar".
- Nunca use como dados de exemplo os estabelecimentos, endereços ou telefones que aparecem nas telas do design: são capturas ilustrativas do Google Maps.

---

## 4. Arquitetura e padrões de código

### 4.1 Backend (Laravel, somente API)

- **Sem telas web:** sem sessões web e sem rotas `web`, com uma única exceção: a página estática `/map-embed`, que só exibe o mapa para o WebView do app no Windows (seção 1.4) e não acessa dados do sistema (os marcadores chegam do app por mensagem). Toda interação passa pela API.
- **Organização:** controllers finos; validação em Form Requests; regras de negócio em Services (`app/Services`); autorização em Policies e Gates por permissão; respostas via API Resources; status como Enums (`app/Enums`). Não concentre funcionalidades em poucos arquivos.
- **Autenticação:** Laravel Sanctum com tokens, um por aparelho, para todos os usuários. Rotas administrativas em `/api/v1/admin/*`, protegidas por middleware que exige perfil, 2FA confirmado, sessão administrativa válida (seção 5.3) e a permissão da ação.
- **API:** prefixo `/api/v1`, JSON, recursos identificados por `uuid` (conteúdos por `slug`), paginação, filtros por query string, erros num formato único (`message`, `errors` por campo, código HTTP correto), rate limiting por rota.
- **E-mails** (códigos de verificação, alertas de segurança) enviados por fila, com textos em português.
- **Documentação da API:** OpenAPI 3, gerada ou mantida em `docs/api/`, com exemplos de requisição e resposta.
- **Testes:** Feature tests para cada endpoint (sucesso, validação, autorização) e Unit tests para os Services. Rodam em MySQL.

### 4.2 Aplicativo (Flutter)

- **Estrutura por funcionalidade:** `lib/core/` (cliente HTTP, configuração, tratamento de erros, tema) e `lib/features/<feature>/{data,domain,presentation}`. A área administrativa fica em `lib/features/admin/`, com rotas protegidas por perfil e permissão (a proteção real é a da API).
- **Bibliotecas:** `dio` (HTTP), `flutter_riverpod` (estado), `flutter_secure_storage` (token), `google_maps_flutter`, `geolocator`, `go_router`, `phosphor_flutter` (ícones), `webview_windows` (mapa no Windows) e `flutter_launcher_icons` (ícone do app gerado a partir de `docs/design/assets/logo.png`, para Android e Windows). Antes de adotar qualquer outro pacote, confirme que ele suporta **Android e Windows**.
- **Duas plataformas, um código:** as telas não usam `Platform.isWindows` espalhado; o que muda por plataforma (mapa, armazenamento seguro, permissões de localização) fica atrás de interfaces em `lib/core/`. No Windows, a janela abre com tamanho de celular grande e pode ser redimensionada; o layout se adapta conforme a seção 4 do README do design.
- **Configuração:** `API_BASE_URL` e chaves via `--dart-define`; nada sensível no código.
- **Interface:** siga o design oficial em `docs/design/`. O `docs/design/README.md` define o fluxo, as cores (tokens), as fontes (Lilita One e Roboto, incluídas em `mobile/assets/fonts/`), os tamanhos e os componentes; as imagens em `docs/design/telas/` mostram cada tela. Centralize cores, fontes e tamanhos no tema do app (`lib/core/theme/`), sem valores fixos espalhados pelas telas. As telas que não existem no design estão descritas nas seções 7 (app) e 8 (área administrativa) do README do design. Elas são criadas junto com a equipe, a partir das telas existentes, seguindo as regras da seção 6 ("Telas novas"): use as skills de design disponíveis na sua sessão para que o resultado tenha identidade própria e não aparência genérica de interface gerada por IA.
- **Ícones, nunca emojis:** em nenhuma tela se usam emojis. Todos os ícones vêm de uma única família, Phosphor Icons, no estilo de traço, sem misturar com os ícones padrão do Material.
- **Logo:** `docs/design/assets/logo.png`, usada como está, no cabeçalho das telas e como ícone do app.
- **Permissão de localização:** pedida só quando o usuário abre o mapa, com alternativa de busca por endereço se negada. A localização do usuário não é enviada nem armazenada além do necessário para a consulta.

### 4.3 Idioma

- Código, nomes de tabelas, classes e variáveis em **inglês**.
- Comentários, documentação, mensagens de commit, textos da interface, e-mails e mensagens de erro para o usuário em **português do Brasil**.

---

## 5. Segurança da informação

A segurança é requisito, não etapa final. Toda funcionalidade nasce já cumprindo estas regras, e o revisor do PR as verifica. Referências: OWASP ASVS (nível 2), OWASP API Security Top 10, OWASP MASVS (app) e LGPD.

### 5.1 Princípios

- **Negar por padrão:** toda rota exige autenticação e autorização, exceto as explicitamente públicas (categorias, pontos ativos, conteúdos publicados, textos legais, cadastro, login, verificação e redefinição de senha).
- **Privilégio mínimo:** cada administrador, usuário de banco, chave de API e token tem só as permissões de que precisa.
- **O servidor é a autoridade:** esconder um botão no app não protege nada. Validações e permissões que valem são as do backend.
- **Defesa em camadas:** uma falha isolada (ex.: token vazado) não pode expor o sistema inteiro.
- **Coleta mínima (LGPD):** só se coleta e se mostra o dado pessoal necessário para a finalidade.

### 5.2 Autenticação de todos os usuários

- **Senha:** mínimo de 8 caracteres, com letras e números, verificada contra senhas vazadas (`Password::min(8)->letters()->numbers()->uncompromised()`). Hash com argon2id ou bcrypt.
- **Login por e-mail ou CPF:** o backend identifica pelo formato. Mesma mensagem de erro para usuário inexistente e senha errada ("E-mail/CPF ou senha incorretos"), para não revelar quem tem conta.
- **Códigos por e-mail** (verificação e redefinição de senha): 6 dígitos gerados com gerador criptograficamente seguro, guardados só com hash, validade de 15 minutos, invalidados após 5 tentativas erradas ou quando um novo é gerado; reenvio limitado a 1 por minuto e 5 por hora. A solicitação de redefinição sempre responde "Se existir uma conta com esses dados, enviamos um código".
- **Limite de tentativas:** login com 5 por minuto por identificador + IP, depois bloqueio progressivo. Limites também em cadastro, códigos, sugestões de ponto e geocodificação.
- **Tokens Sanctum:** um por aparelho (com nome do aparelho); expiração de 30 dias para cidadãos; revogados no logout, na troca ou redefinição de senha (todos, exceto o atual na troca), na suspensão e na exclusão da conta. Usuário suspenso recebe 403 em qualquer rota autenticada.
- **Aparelhos conectados:** o usuário vê e encerra seus tokens no Perfil.
- **2FA (TOTP)** opcional para cidadãos e obrigatório para administradores.

### 5.3 Administradores

- **Sem cadastro de administradores.** O perfil é dado a um usuário existente, ativo e com e-mail verificado, por quem tem `admins.manage`, com confirmação de senha. O usuário recebe e-mail avisando.
- **Senha de administrador:** mínimo de 12 caracteres, verificada contra senhas vazadas. Ao receber o perfil, `must_change_password = true` obriga a definir uma senha nova que cumpra a regra.
- **2FA obrigatório (TOTP)** com aplicativo autenticador e códigos de recuperação de uso único. Sem 2FA confirmado, o administrador só acessa a configuração do 2FA, e as rotas `/admin` respondem 403.
- **Login em duas etapas:** e-mail/CPF + senha → a API devolve um *challenge* de uso único, válido por 5 minutos (não um token de acesso) → código do 2FA ou de recuperação → token de acesso.
- **Bloqueio:** após 5 tentativas erradas (senha ou código), a conta fica bloqueada por 15 minutos e o evento é registrado. Alerta por e-mail em login a partir de aparelho ou IP novo.
- **Sessão curta:** token de administrador expira em 8 horas e é invalidado após 30 minutos sem uso (verificação por `last_used_at` a cada requisição).
- **Reautenticação:** ações sensíveis (dar/remover perfil, suspender usuário, alterar permissões, alterar configurações, gerar novos códigos de recuperação) exigem a senha confirmada nos últimos 10 minutos (`POST /me/confirm-password`).
- **Proteções:** o último usuário com perfil `is_system` não pode perder o perfil, ser suspenso nem excluir a conta; ninguém altera o próprio perfil nem as próprias permissões.
- **Auditoria:** login com sucesso e com falha, bloqueios, troca de senha, configuração do 2FA e toda ação administrativa vão para `admin_activity_logs`.

### 5.4 Autorização e proteção da API

- **Policies em toda ação.** Ter o `uuid` de um recurso não dá acesso a ele: sempre verificar propriedade (ex.: "minhas sugestões" filtra pelo usuário logado) ou permissão.
- **Validação** de toda entrada em Form Requests, com tipos, tamanhos e formatos; coordenadas dentro das faixas válidas; CPF pelos dígitos verificadores.
- **Mass assignment:** `$fillable` explícito; nunca `$request->all()` em `create`/`update`. Campos como `status`, `role_id`, `must_change_password` e `reviewed_by_user_id` nunca vêm da requisição do usuário comum.
- **SQL:** só Eloquent/Query Builder com parâmetros; consultas espaciais com bindings, nunca com valores concatenados.
- **Respostas:** só pelos API Resources, com lista explícita de campos. Nada de devolver o model inteiro.
- **Paginação obrigatória** com limite máximo (ex.: 100) e limite de pontos por consulta de mapa, para impedir extração em massa.
- **Markdown** dos conteúdos: armazenado como texto e renderizado no app sem HTML bruto; links validados (só `https`).
- **Erros:** `APP_DEBUG=false` em produção, sem stack trace nem SQL nas respostas; mensagem genérica + identificador de correlação, com detalhes só no log.
- **Transporte:** HTTPS obrigatório (TLS 1.2+) com HSTS; a API não habilita CORS, pois não há cliente web.

### 5.5 Dados pessoais e CPF

- **CPF:** guardado só criptografado (`cpf_encrypted`) + HMAC-SHA256 com chave própria do `.env` (`cpf_hash`) para login e unicidade. Nunca em logs, auditoria ou respostas da API; na área administrativa, sempre mascarado (`***.456.789-**`).
- **Logs** não contêm senhas, tokens, códigos, CPF, e-mail completo nem coordenadas do usuário.
- **Área administrativa:** e-mail dos usuários mascarado nas listagens; dados completos só no detalhe, para quem tem permissão, e o acesso fica registrado.
- **Localização do usuário:** usada só para a consulta do mapa, nunca armazenada.
- **Direitos do titular (LGPD, art. 18):** o usuário vê os dados que o EcoMap guarda sobre ele, corrige, revoga consentimentos opcionais e exclui a conta pelo app.
- **Incidente com dados pessoais:** registrar, conter, avaliar o risco e, se houver risco relevante, comunicar à ANPD e aos titulares no prazo da regulamentação vigente.

### 5.6 Uploads e arquivos

- Só imagens JPEG, PNG ou WebP (ex.: capa de conteúdo), com tipo verificado pelo conteúdo, não pela extensão, e tamanho máximo definido.
- Imagens reprocessadas no servidor (o que remove EXIF, inclusive GPS); SVG não aceito.
- Nome de arquivo aleatório; armazenamento fora da pasta pública; acesso por URL assinada com expiração quando o arquivo não for público.

### 5.7 Aplicativo (Android e Windows)

- **Token** guardado só no `flutter_secure_storage` (Keystore no Android, armazenamento protegido do Windows), nunca em `SharedPreferences` ou arquivo.
- **Página do mapa no Windows** (`/map-embed`): só HTTPS, sem dados do usuário na URL, Content-Security-Policy liberando apenas os domínios do Google Maps, e o WebView aceita mensagens só dessa origem.
- **Só HTTPS:** Android com `usesCleartextTraffic=false` e Network Security Config; iOS com ATS ativo. Em desenvolvimento, exceção apenas para o endereço local.
- **Build de release** ofuscado (`--obfuscate --split-debug-info`); logs de depuração desligados em release.
- **Nenhum segredo no app.** A chave do Google Maps embutida no app é pública por natureza: a proteção é a restrição por pacote/bundle e por API no Google Cloud.
- **Sessão:** resposta 401 apaga o token e volta ao login; logout apaga o token local e o revoga no servidor.
- **Telas da área administrativa** não ficam em cache após o logout ou a expiração da sessão de administrador.
- **Permissões mínimas:** localização só "durante o uso", pedida no momento em que o mapa precisa dela.
- **Links externos** (site do ponto) abertos no navegador do sistema, nunca em WebView com acesso ao app.

### 5.8 Segredos, dependências e infraestrutura

- **Segredos** só em `.env` (nunca versionado) e nos Secrets do GitHub; diferentes por ambiente; trocados imediatamente se vazarem. Inclui `APP_KEY`, `CPF_HASH_KEY`, credenciais do banco e de e-mail e chaves do Google.
- **Dependências:** `composer audit` no CI; revisar atualizações de segurança do Composer e do Flutter a cada mês; ativar o Dependabot do GitHub para alertas.
- **Banco de dados:** não exposto à internet; usuário da aplicação sem privilégios administrativos; backups diários criptografados, guardados fora do servidor, com retenção de 30 dias e teste de restauração mensal.
- **Servidor:** acesso SSH só por chave, sem login de root; usuário de deploy sem `sudo`; firewall liberando só 443 (e 80 para redirecionar) e SSH; atualizações de segurança automáticas; proteção contra força bruta no SSH (ex.: fail2ban).
- **Monitoramento:** alertas para picos de falhas de login, erros 5xx e uso anormal das APIs do Google.

### 5.9 Verificação

- Todo PR passa pelo checklist de segurança do template.
- Testes automatizados cobrem: acesso negado sem token, acesso negado sem permissão, acesso administrativo sem 2FA, expiração da sessão de administrador, acesso a recurso de outro usuário (IDOR), limites de tentativas, códigos expirados e reutilizados, bloqueio e mascaramento de dados.
- Antes da produção, revisar o sistema com o checklist do OWASP ASVS nível 2 e registrar o resultado em `docs/seguranca.md`.

---

## 6. Planos de execução

Siga os planos **em ordem**. Cada plano termina com um ou mais PRs abertos e com o CI verde; o plano seguinte começa a partir da `main` atualizada depois do merge. Em cada plano: explique as decisões técnicas tomadas, documente a estrutura de pastas e os arquivos criados e valide o funcionamento antes de considerar a entrega concluída.

### Plano 0 — Preparação

**Objetivo:** ambiente pronto e repositório entendido.

1. Clonar o repositório e ativar os hooks (seção 2.1).
2. Ler `docs/etapa-1-modelagem-banco.md`, `docs/fluxo-de-desenvolvimento.md`, `docs/design/README.md` e os workflows em `.github/workflows/`.
3. Verificar as ferramentas: PHP 8.3, Composer, MySQL 8.0.16+, Flutter estável, Android SDK, Git, GitHub CLI (`gh`).
4. Confirmar com o responsável se a proteção da `main` já está ativa (`scripts/setup-github-repo.sh`) e se existem issues para vincular aos PRs; se não houver, criar as issues dos planos 1 a 6.

**Concluído quando:** ferramentas verificadas e relatório do que falta instalar ou configurar.

### Plano 1 — Fundação do backend e banco de dados

**Branch sugerida:** `feat/backend-foundation`

1. Criar o projeto Laravel em `backend/`, somente API; configurar `.env.example` (sem valores reais), timezone UTC, locale `pt_BR`, MySQL.
2. Validar no MySQL alvo a coluna espacial gerada `POINT SRID 4326` com `SPATIAL INDEX` e registrar o resultado.
3. Criar todas as migrations conforme a modelagem: tipos, `COMMENT` em português, PKs, FKs com as ações `ON DELETE` definidas, índices, `CHECK` constraints, `FULLTEXT`.
4. Criar os Models com relacionamentos, casts (incluindo `encrypted`), Enums e soft deletes.
5. Criar `EssentialSeeder` e `DemoSeeder` (seção 3.4).
6. Ajustar `phpunit.xml` para testes em MySQL e criar testes das migrations e relacionamentos.

**Concluído quando:** `php artisan migrate:fresh --seed` roda sem erro, a consulta de proximidade usa o índice espacial (verificar com `EXPLAIN`), testes passam e o CI fica verde.

### Plano 2 — Autenticação, permissões e auditoria

**Branch sugerida:** `feat/auth-permissions`

1. Cadastro com consentimentos, login por e-mail ou CPF, logout, códigos de verificação de e-mail e de redefinição de senha (seção 5.2).
2. Tokens por aparelho, listagem e encerramento de aparelhos, troca de senha.
3. 2FA (TOTP) com códigos de recuperação; login em duas etapas para administradores com *challenge*; sessão administrativa curta; confirmação de senha para ações sensíveis (seção 5.3).
4. Perfis e permissões: Gates/Policies baseados em `permissions`; dar e remover perfil; proteção dos perfis `is_system` e do último super administrador.
5. Registro automático em `admin_activity_logs`, removendo campos sensíveis.
6. Exclusão de conta com anonimização (seção 3.3).

**Concluído quando:** testes cobrem os fluxos acima, inclusive os casos negativos da seção 5.9; CI verde.

### Plano 3 — Regras de negócio e API REST

**Branch sugerida:** uma por módulo (ex.: `feat/collection-points-api`, `feat/content-api`, `feat/admin-api`)

Endpoints mínimos (`/api/v1`):

| Área | Endpoints |
|---|---|
| Autenticação | `POST auth/register`, `POST auth/login`, `POST auth/two-factor-challenge`, `POST auth/logout`, `POST auth/email/verify`, `POST auth/email/resend`, `POST auth/password/forgot`, `POST auth/password/reset` |
| Perfil e segurança | `GET me`, `PATCH me`, `PUT me/password`, `DELETE me`, `POST me/confirm-password`, `GET me/consents`, `PATCH me/consents/{type}`, `GET me/devices`, `DELETE me/devices/{id}`, `DELETE me/devices` (todos os outros), `POST me/two-factor`, `POST me/two-factor/confirm`, `DELETE me/two-factor` (só cidadãos), `POST me/two-factor/recovery-codes` |
| Público | `GET waste-categories`, `GET waste-categories/{uuid}`, `GET collection-points` (filtros: `category`, `lat`+`lng`+`radius`, `bbox`, `search`), `GET collection-points/{uuid}`, `GET content-categories`, `GET educational-contents` (filtros: `category`, `search`), `GET educational-contents/{slug}`, `GET legal/{document}` |
| Endereços e geocodificação | `GET geocoding/reverse?lat=&lng=`, `GET places/autocomplete?q=`, `GET places/{placeId}` (autenticados, com limite; o backend chama o Google com a chave de servidor); `GET map-embed` (página do mapa para o WebView do Windows, sem dados do sistema) |
| Sugestões | `POST me/collection-point-suggestions`, `GET me/collection-point-suggestions`, `GET me/collection-point-suggestions/{uuid}` |
| Administração (`admin/`) | `GET admin/dashboard`; `GET admin/collection-points?status=pending` e `GET admin/collection-points/{uuid}/nearby`; `POST admin/collection-points/{uuid}/approve` (com correções), `.../reject` (com `reason_code`, `comment` e `duplicate_of`), `.../activate`, `.../deactivate`; CRUD de pontos de coleta (com horários e categorias), categorias de resíduos, categorias de conteúdo e conteúdos; `GET admin/users`, `GET admin/users/{uuid}`, `POST admin/users/{uuid}/suspend`, `.../reactivate`; `PUT admin/users/{uuid}/role`, `DELETE admin/users/{uuid}/role`, `DELETE admin/users/{uuid}/devices`; CRUD de perfis e suas permissões; `GET admin/activity-logs`; `GET admin/statistics`; `GET/PUT admin/settings` |

Para cada módulo: Service com as regras (máquina de estados dos pontos, validação de horários sem sobreposição, limite diário de sugestões, detecção de duplicidade, controle de concorrência na aprovação), Form Requests, Policies, Resources, testes e documentação OpenAPI.

**Concluído quando:** todos os endpoints documentados em `docs/api/`, testados (Feature tests e requisições reais de exemplo) e com CI verde.

### Plano 4 — Aplicativo Flutter (área do cidadão)

**Branch sugerida:** `feat/mobile-foundation`, depois uma por funcionalidade

1. Criar o projeto em `mobile/` para **Android e Windows**, com a estrutura da seção 4.2, o tema a partir dos tokens do design, as fontes, os ícones Phosphor e o ícone do app gerado da logo.
   - **Logo no início, validar o mapa no Windows** (Maps JavaScript API no WebView2, seção 1.4): mapa centrado, marcadores coloridos, toque no marcador e arraste para escolher posição. Se houver bloqueio, pare e relate antes de construir as telas.
2. Cliente HTTP com token, tratamento de erros e `API_BASE_URL` via `--dart-define`.
3. As 6 telas do design (login, início, escolha do lixo, pontos de coleta, detalhes, tipos aceitos) e as telas novas da seção 7 do README do design: cadastro, verificação de e-mail, redefinir senha, perfil, segurança (com 2FA), privacidade, excluir conta, guia da categoria, conteúdos educativos, sugerir ponto, minhas sugestões e todos os estados.
4. Integração com Google Maps (chave por plataforma, fora do repositório) e com a localização do aparelho.
5. Testes de widget e de unidade para a camada de dados.

**Concluído quando:** o app roda num emulador Android **e no Windows** contra o backend local com dados de exemplo, os fluxos funcionam de ponta a ponta nas duas plataformas, as telas novas parecem do mesmo app que as do design e o CI fica verde.

### Plano 5 — Área administrativa no app

**Branch sugerida:** `feat/admin-area` (ou uma por seção)

1. Entrada pelo Perfil, login com código do 2FA, primeiro acesso (troca de senha + configuração do 2FA), expiração da sessão de administrador e confirmação de senha nas ações sensíveis.
2. Início da área com indicadores e a lista de seções conforme as permissões.
3. **Tela de aprovação** exatamente como especificada na seção 8.3 do README do design.
4. Demais seções da seção 8.4: pontos (com seleção no mapa), categorias, conteúdos, usuários, administradores e perfis, histórico, configurações e estatísticas.
5. Testes de widget dos fluxos de aprovação e de permissão.

**Concluído quando:** um administrador consegue gerenciar todo o sistema pelo app, sem acessar o banco; usuários sem permissão não veem nem acessam as seções; CI verde.

### Plano 6 — Testes e validação integrada

**Branch sugerida:** `test/integration`

1. Revisar a cobertura de testes de cada módulo e completar lacunas.
2. Testes de integração ponta a ponta: cadastro → verificação de e-mail → mapa → filtro → detalhes; sugestão de ponto → aprovação na área administrativa → ponto visível no mapa; recusa → motivo visível em Minhas sugestões; publicação de conteúdo → leitura; dar perfil → primeiro acesso com 2FA; exclusão de conta → anonimização.
3. Verificar a segurança com a seção 5.9 e o checklist do OWASP ASVS nível 2; registrar em `docs/seguranca.md`.
4. Relatório final: o que foi testado, resultados, pendências e o que não pôde ser verificado.

**Concluído quando:** relatório entregue, todos os testes passando e CI verde.

### Plano 7 — Geração do APK e do EXE

**Branch sugerida:** `ci/release-builds`

1. Configurar a assinatura do Android: gerar a keystore de release com o responsável, guardá-la nos Secrets do GitHub e configurar o `build.gradle` para lê-la de variáveis de ambiente.
2. Criar o script do Inno Setup (`mobile/windows/installer/ecomap.iss`) com nome, versão, ícone, atalhos e desinstalador.
3. Criar `.github/workflows/release.yml` (seção 1.5): tag `v*` → APK assinado e instalador EXE → Release do GitHub com notas da versão.
4. Gerar uma versão de teste (ex.: `v0.1.0`), instalar o APK num celular Android real e o EXE num Windows limpo, e repetir os fluxos principais nas duas instalações.
5. Documentar em `docs/release.md`: como gerar uma versão, onde fica a keystore, como instalar e o aviso do SmartScreen.

**Concluído quando:** a Release do GitHub contém `EcoMap-<versão>.apk` e `EcoMap-Setup-<versão>.exe`, os dois instalados e testados em aparelhos reais, apontando para a API de produção.

---

## 7. Regras gerais de conduta

1. **Não crie funcionalidades que não estejam nesta especificação.** Se algo parecer necessário e não estiver aqui, pergunte.
2. **Não use dados fictícios como se fossem reais.** Dados de exemplo sempre identificados (seção 3.4).
3. **Explique as decisões técnicas** em cada PR e documente a estrutura de pastas e os arquivos criados.
4. **Valide antes de declarar pronto:** rode os testes e os comandos do CI; relate com honestidade o que passou, o que falhou e o que não foi possível verificar.
5. **Priorize soluções profissionais, seguras e de fácil manutenção.**
6. **Em caso de conflito**, `docs/etapa-1-modelagem-banco.md` prevalece sobre este resumo para o banco de dados, `docs/design/README.md` prevalece para as telas, e o responsável pelo projeto prevalece sobre todos.
