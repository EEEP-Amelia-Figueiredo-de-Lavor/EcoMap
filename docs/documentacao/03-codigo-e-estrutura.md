# 3. Código e estrutura

Esta parte é para quem vai manter ou continuar o EcoMap. Ela explica como o sistema é dividido, onde fica cada coisa no código e como testar e publicar.

## Visão geral

```
 ┌───────────────────────────┐        HTTPS / JSON         ┌──────────────────────────┐
 │  App EcoMap (Flutter)     │  ─────────────────────────▶ │  API REST (Laravel)      │
 │  Android (APK) e Windows  │  ◀───────────────────────── │  backend/                │
 │  mobile/                  │       token Sanctum         │                          │
 └─────────────┬─────────────┘                             └───────┬────────┬─────────┘
               │ mapa                                              │        │
               ▼                                                   ▼        ▼
   Google Maps (Android SDK /                              MariaDB/MySQL   Google Places,
   página /map-embed no Windows)                           (só a API       Geocoding e Routes
   ou OpenStreetMap, sem chave                             acessa)         (chave só no servidor)

 Site de divulgação (site/): HTML + PHP simples, download do APK, termos e privacidade
```

- **Não existe painel web.** Cidadãos e administradores usam o mesmo app; a administração é uma área do app que só aparece para quem tem perfil administrativo.
- **Os dados são do EcoMap.** O Google é usado só para desenhar o mapa, buscar endereços e traçar rotas. Pontos de coleta, conteúdos e contas ficam no banco do EcoMap.
- **As chaves do Google ficam no servidor.** O app pede endereços e rotas à API, que chama o Google com limite de uso.

## Pastas do repositório

| Pasta | O que tem |
|---|---|
| `backend/` | API REST em PHP 8.3 + Laravel 13 (Sanctum para tokens, Google2FA para a verificação em duas etapas) |
| `mobile/` | App em Flutter + Dart, gerado para Android e Windows |
| `site/` | Página de divulgação: `index.html`, `estilo.css`, `termos.php`, `privacidade.php`, `legal.php` |
| `docs/` | Documentação, incluindo o design (`docs/design/`) e esta pasta |
| `scripts/` | `deploy-backend.sh`, rodado no servidor pelo deploy |
| `.github/workflows/` | CI (`ci.yml`), deploy (`deploy.yml`), build do APK (`apk.yml`) e checagem de PR (`pr-lint.yml`) |
| `.githooks/` | Hooks locais do Git (`git config core.hooksPath .githooks`) |

## Backend (`backend/`)

### Organização do código

| Pasta | Responsabilidade |
|---|---|
| `routes/api.php` | Todas as rotas, com prefixo `/api/v1` |
| `routes/console.php` | Comando `ecomap:apply-retention` e o agendamento diário (03:30) |
| `app/Http/Controllers/Api/V1/` | Controllers públicos e do usuário (`AuthController`, `CollectionPointController`, `SuggestionController`, `MeController`, `CatalogController`, `GeocodingController`, `RouteController`, `TwoFactorController`, `DeviceController`, `MediaController`) |
| `app/Http/Controllers/Api/V1/Admin/` | Controllers da área administrativa (pontos, categorias, conteúdos, usuários, perfis, configurações, histórico, painel) |
| `app/Http/Requests/` | Validação de cada requisição (Form Requests) |
| `app/Http/Resources/` | Formato do JSON devolvido ao app |
| `app/Http/Middleware/` | `ForceJsonResponse`, `SecurityHeaders`, `CorrelationId`, `EnsureUserIsActive`, `EnsurePasswordChanged`, `EnsureAdminAccess`, `RequirePasswordConfirmation`, `TrustConfiguredProxies` |
| `app/Services/` | Regras de negócio. Os controllers só recebem a requisição e chamam um service |
| `app/Models/` e `app/Enums/` | Modelos Eloquent e listas fixas (status do ponto, tipo de ponto, etc.) |
| `app/Policies/` | Quem pode fazer o quê |
| `app/Mail/` | E-mails em HTML (códigos de verificação e avisos de segurança) |
| `app/Console/Commands/` | `ecomap:admin` (criar ou promover administrador) |
| `database/migrations/` | Estrutura do banco e migrations de dados (textos educativos, pontos de Iguatu) |
| `database/seeders/` | `EssentialSeeder` (dados de todos os ambientes) e `DemoSeeder` (dados fictícios, **nunca em produção**) |
| `tests/` | Testes de recurso (Feature) com PHPUnit |

Principais services:

| Service | O que faz |
|---|---|
| `Auth/AuthService` | Login, bloqueio após 5 erros, verificação em duas etapas |
| `AccountService` | Cadastro, troca e redefinição de senha, troca de e-mail, desbloqueio |
| `VerificationCodeService` | Códigos de 6 dígitos por e-mail (confirmação, senha, desbloqueio) |
| `CollectionPointService` | Sugestão, revisão, aprovação e recusa de pontos, detecção de duplicidade, limite diário |
| `GeoQuery` | Busca por área visível e por raio, só com latitude e longitude (compatível com MariaDB e MySQL) |
| `GoogleMapsService` / `OsmGeocoder` | Busca de endereços: Google quando há chave; senão, OpenStreetMap |
| `GoogleRoutesService` | Rotas pelo Google Routes, com limite diário (`GOOGLE_ROUTES_DAILY_LIMIT`, padrão 300) |
| `EducationalContentService` / `ImageService` | Conteúdos da aba Aprenda e capas |
| `SettingsService` | Configurações gerais (`app_settings`) |
| `RetentionService` | Apaga dados antigos conforme os prazos de retenção (LGPD) |
| `AdminActivityLogger` | Histórico de ações dos administradores |

### Rotas da API (resumo)

| Grupo | Exemplos | Acesso |
|---|---|---|
| Autenticação | `auth/register`, `auth/login`, `auth/password/forgot`, `auth/password/reset`, `auth/unlock` | Público, com limite de requisições |
| Catálogo | `waste-categories`, `collection-points`, `content-categories`, `educational-contents`, `legal/{document}` | Público |
| Rotas | `routes` | Público, com limite por aparelho e limite diário do servidor |
| Conta | `me`, `me/password`, `me/devices`, `me/two-factor`, `me/consents` | Usuário logado |
| Sugestões | `me/collection-point-suggestions` | Usuário logado (5 por dia) |
| Endereços | `geocoding/reverse`, `places/autocomplete`, `places/{id}` | Usuário logado, com limite |
| Administração | `admin/...` | Perfil administrativo + permissão da seção; ações sensíveis pedem a senha de novo |

### Banco de dados

MariaDB 11+ (produção) ou MySQL 8.0.16+. Os testes nunca usam SQLite. Tabelas principais:

| Tabela | Guarda |
|---|---|
| `users`, `user_consents`, `verification_codes`, `personal_access_tokens` | Contas, consentimentos (LGPD), códigos por e-mail e tokens por aparelho |
| `roles`, `permissions`, `role_permissions` | Perfis administrativos e permissões |
| `waste_categories` | Tipos de resíduo (cor, ícone, orientações, riscos) |
| `collection_points`, `collection_point_schedules`, `collection_point_waste_categories` | Pontos de coleta, horários e categorias aceitas (com condições) |
| `collection_point_reviews` | Histórico de aprovações e recusas |
| `content_categories`, `educational_contents` | Conteúdos da aba Aprenda |
| `admin_activity_logs` | Histórico das ações dos administradores |
| `app_settings` | Configurações gerais e textos legais |
| `jobs`, `failed_jobs`, `cache` | Fila de e-mails e cache |

Detalhes de cada coluna: [modelagem do banco](../etapa-1-modelagem-banco.md).

### Segurança

- **Senhas** com regras mínimas (mais fortes para administradores) e guardadas com hash.
- **Bloqueio** da conta após 5 senhas erradas, em qualquer aparelho; desbloqueio por código no e-mail.
- **Verificação em duas etapas** (TOTP): opcional para cidadãos e obrigatória para administradores, com códigos de recuperação.
- **Tokens por aparelho** (Sanctum): a pessoa vê e desconecta aparelhos. Trocar a senha desconecta os outros.
- **Troca de e-mail** pede a senha atual e confirmação por código no e-mail novo; o e-mail antigo recebe um aviso.
- **Reautenticação** em ações administrativas sensíveis e **nenhuma autoaprovação** de sugestões.
- **Logs sem dados sensíveis:** erros não guardam os valores dos parâmetros (`zend.exception_ignore_args`), então senhas nunca vão para o log.
- **Cabeçalhos de segurança**, respostas sempre em JSON e limites de requisições por rota.

### Administradores

O primeiro administrador é criado no servidor:

```bash
php artisan ecomap:admin email@dominio.com --name="Nome"            # pede a senha sem mostrar
php artisan ecomap:admin email@dominio.com --generate-password      # gera uma senha provisória
php artisan ecomap:admin email@dominio.com --promote                # promove uma conta existente
```

Os demais são criados pelo app, em **Administradores e perfis**.

### Rodar localmente

```bash
cd backend
composer install
cp .env.example .env          # banco, e-mail e, se tiver, chaves do Google
php artisan key:generate
php artisan migrate --seed    # dados essenciais
php artisan db:seed --class=DemoSeeder   # opcional: dados fictícios
php artisan serve             # API em http://127.0.0.1:8000/api/v1
php artisan queue:work        # em outro terminal: envia os e-mails
```

Sem chave do Google no `.env`, a busca de endereços usa o OpenStreetMap.

## App (`mobile/`)

### Tecnologias

Flutter + Dart, com:
- **Riverpod** para estado;
- **go_router** para navegação;
- **Dio** para HTTP;
- **flutter_secure_storage** para guardar o token;
- **google_maps_flutter** (Android), **webview_windows** (mapa no Windows) e **flutter_map** (OpenStreetMap, quando o Google está desligado);
- **geolocator**, **image_picker**, **flutter_markdown_plus** e **qr_flutter**.

### Organização

```
mobile/lib/
├── app/            rotas (routes.dart), router e o widget principal
├── core/
│   ├── config/     AppConfig: API_BASE_URL, GOOGLE_MAPS e outros --dart-define
│   ├── map/        EcoMapView e os motores de mapa (Android, Windows, OpenStreetMap), rotas, pinos
│   ├── network/    cliente HTTP, erros da API
│   ├── location/   localização do aparelho
│   ├── storage/    token
│   ├── theme/      cores, textos, ícones (tema claro e escuro)
│   └── widgets/    componentes compartilhados (BShell com as abas, botões, campos, estados)
└── features/       uma pasta por área, cada uma com data/ (repositório), domain/ (modelos) e presentation/ (telas)
    ├── auth/         login, cadastro, códigos, 2FA, desbloqueio
    ├── map/          mapa, escolha do lixo, detalhes e tipos aceitos
    ├── suggestions/  sugerir ponto e minhas sugestões
    ├── content/      aba Aprenda e artigos
    ├── profile/      perfil, segurança, privacidade, exclusão da conta
    └── admin/        área administrativa inteira
```

**Mapa:** as telas usam só o `EcoMapView`, que escolhe o motor pela plataforma:
- **Android:** Google Maps nativo.
- **Windows:** a página `/map-embed` do backend (Maps JavaScript API) dentro do WebView2. O app e a página trocam mensagens em JSON.
- **Sem `GOOGLE_MAPS=true` no build:** OpenStreetMap com `flutter_map`, sem chave.

### Configuração do build

| `--dart-define` | Uso |
|---|---|
| `API_BASE_URL` | Endereço da API. Produção: `https://api-ecomap.educational-labs.com/api/v1` |
| `GOOGLE_MAPS=true` | Liga o Google Maps e as rotas do Google |

No Android, a chave do Maps (`MAPS_API_KEY`) vem de variável de ambiente ou do `android/local.properties`, que fica fora do Git. No Windows não precisa de chave no build: o mapa vem do servidor.

```bash
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1

# Windows (produção)
flutter build windows --release --dart-define=API_BASE_URL=https://api-ecomap.educational-labs.com/api/v1 --dart-define=GOOGLE_MAPS=true
# Android (produção)
flutter build apk --release --dart-define=API_BASE_URL=https://api-ecomap.educational-labs.com/api/v1 --dart-define=GOOGLE_MAPS=true
```

O exe fica em `build/windows/x64/runner/Release/`; distribua a **pasta inteira**.

## Testes

| Onde | Como rodar | Quantidade |
|---|---|---|
| Backend | `php artisan test` (usa o banco separado `ecomap_test`, que é apagado a cada execução) | 119 testes |
| App | `flutter test` | 46 testes |

**Nunca rode os testes do backend apontando para o banco de desenvolvimento ou de produção.** O `phpunit.xml` já força o `ecomap_test`.

## Fluxo de trabalho e publicação

1. **Branch e PR:** toda mudança entra por Pull Request, com título no padrão Conventional Commits (`feat:`, `fix:`, `docs:`...). Detalhes em [fluxo de desenvolvimento](../fluxo-de-desenvolvimento.md).
2. **CI** (`ci.yml`): roda só o que mudou:
   - backend em **MariaDB e MySQL**, com Pint e testes;
   - app com `flutter analyze` e testes;
   - build do Windows.
   O check `ci-ok` resume tudo.
3. **Deploy** (`deploy.yml`): depois do merge na `main` com CI verde, publica o backend e o site no servidor por SSH. O ambiente `production` pede **aprovação manual** no GitHub Actions. O script `scripts/deploy-backend.sh`:
   - coloca a API em manutenção;
   - instala as dependências;
   - faz **backup do banco** (`mariadb-dump`) antes das migrations;
   - roda as migrations e recria os caches;
   - reinicia a fila.
4. **APK** (`apk.yml`): build manual no GitHub Actions, informando a URL da API e o modo (debug ou release). O APK publicado vai para a pasta `baixar/` do site.
5. **Servidor:** veja [servidor: API e banco](../servidor-api-e-banco.md) para a primeira instalação, o `.env`, a fila (`queue:work`) e o agendador (`schedule:run`).

## Onde mexer para...

| Quero... | Onde |
|---|---|
| Mudar um texto da aba Aprenda | Pelo app (Admin → Conteúdos) ou em `backend/database/seeders/EducationalTextsSeeder.php` para instalações novas |
| Criar uma categoria de resíduo | Admin → Categorias de resíduos (ou migration de dados, como `add_cooking_oil_category`) |
| Mudar uma regra de sugestão ou aprovação | `backend/app/Services/CollectionPointService.php` |
| Mudar a aparência | `mobile/lib/core/theme/` e o [design](../design/README.md) |
| Mudar uma tela | `mobile/lib/features/<área>/presentation/` |
| Ajustar limites (sugestões por dia, raio do mapa) | Admin → Configurações |
