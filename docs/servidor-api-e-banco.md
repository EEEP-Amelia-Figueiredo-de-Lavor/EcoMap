# Servidor: API e banco de dados

Este documento diz **o que vai para o servidor**, como configurar na primeira vez e como avisar a equipe depois que estiver no ar.

## 1. O que sobe e o que não sobe

| Vai para o servidor | Não vai para o servidor |
|---|---|
| `backend/` (API Laravel) | `mobile/` (o app é instalado no celular/PC: APK e exe) |
| Banco **MariaDB** ou MySQL 8 (`ecomap`) | `docs/`, `.github/`, `scripts/` (ficam só no GitHub) |
| Worker da fila (`php artisan queue:work`) | Dados de exemplo (`DemoSeeder`) |
| Agendador (`schedule:run` no cron) | O banco de testes `ecomap_test` |

O app só precisa saber o endereço da API (`API_BASE_URL`, informado no build do APK/exe). O banco **não** fica exposto na internet: só a API acessa o banco.

## 2. Requisitos

- PHP 8.3 com as extensões `pdo_mysql`, `mbstring`, `openssl`, `curl`, `gd`, `fileinfo`, `intl` e `zip`.
- Composer 2 e MariaDB 11+ (`DB_CONNECTION=mariadb`) ou MySQL 8 (`DB_CONNECTION=mysql`).
- Um servidor web (Nginx ou Apache) apontando para `backend/public`, com **HTTPS** (certificado do Let's Encrypt, por exemplo). Libere só as portas 443 e 80 (a 80 apenas redireciona para a 443), além do SSH.
- No `php.ini`, `expose_php = Off`, para não revelar a versão do PHP. A API também remove o cabeçalho `X-Powered-By`.
- No Nginx, use `proxy_set_header X-Forwarded-For $remote_addr;` (substitui o valor do cliente) e `X-Forwarded-Proto $scheme`.
- Saída para a internet por HTTPS, usada para e-mail, OpenStreetMap e Google. Se o PHP der `cURL error 60`, configure `curl.cainfo` e `openssl.cafile` no `php.ini` apontando para um bundle de certificados de CA.

## 3. Primeira instalação

```bash
git clone https://github.com/EEEP-Amelia-Figueiredo-de-Lavor/EcoMap.git
cd EcoMap/backend
composer install --no-dev --optimize-autoloader
cp .env.example .env        # depois edite (seção 4)
php artisan key:generate
php artisan migrate --force
php artisan db:seed --force # só os dados essenciais (EssentialSeeder)
php artisan storage:link
php artisan config:cache && php artisan route:cache
```

O banco precisa existir antes do `migrate`. O usuário da aplicação deve ter acesso **apenas** ao banco `ecomap`:

```sql
CREATE DATABASE ecomap CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'ecomap'@'localhost' IDENTIFIED BY '<senha forte>';
GRANT ALL PRIVILEGES ON ecomap.* TO 'ecomap'@'localhost';
```

> **Nunca** rode `php artisan db:seed --class=DemoSeeder` em produção. Ele cria contas e pontos fictícios.

## 4. Variáveis do `backend/.env`

O `.env` de produção é criado à mão no servidor e **nunca** vai para o repositório.

| Variável | Valor em produção |
|---|---|
| `APP_ENV` / `APP_DEBUG` | `production` / `false` |
| `APP_URL` | URL pública da API, com `https://` |
| `TRUSTED_PROXIES` | IP do proxy reverso que fica na frente da API (ex.: `127.0.0.1` com Nginx na mesma máquina). Só desse IP a API aceita `X-Forwarded-For`; vazio = nenhum. **Nunca `*`** com a API exposta direto, senão é possível forjar o IP e escapar do limite de tentativas de login |
| `DB_*` | Banco `ecomap`, com o usuário da seção 3 |
| `QUEUE_CONNECTION` | `database` (os e-mails saem pela fila) |
| `MAIL_*` | SMTP. Com Gmail: `smtp.gmail.com`, porta `587`, uma **senha de app** e `MAIL_FROM_ADDRESS` igual ao usuário |
| `CPF_HASH_KEY` | Valor longo e aleatório. **Não mude depois de criar contas**, senão os CPFs já salvos deixam de bater |
| `ECOMAP_SUPER_ADMIN_*` | Primeiro administrador, criado pelo `EssentialSeeder`. Troque a senha no primeiro acesso |
| `GEOCODING_PROVIDER` | `auto`: usa o Google se houver chave e o OpenStreetMap se não houver. Também aceita `osm`, `google` ou `off` |
| `GEOCODING_USER_AGENT` | Identificação com contato, exigida pela política do Nominatim |
| `GOOGLE_MAPS_SERVER_KEY` | Opcional. Usada nos endereços e nas rotas. Sem a chave, o OpenStreetMap preenche os endereços |
| `GOOGLE_MAPS_JS_KEY` | Opcional. Mapa do app Windows |
| `GOOGLE_ROUTES_DAILY_LIMIT` | Teto de rotas por dia no servidor (padrão: 300) |

### Google Maps

O app usa o OpenStreetMap enquanto não houver chaves. Para usar o Google, crie no Google Cloud (projeto com faturamento ativo):

| Chave | APIs permitidas | Restrição | Onde configurar |
| --- | --- | --- | --- |
| Android | Maps SDK for Android | pacote `br.com.ecomap.ecomap` + SHA-1 do certificado de assinatura | secret `MAPS_API_KEY` do ambiente `release` no GitHub |
| Servidor | Places API (New), Geocoding API, Routes API | IP de saída do servidor | `GOOGLE_MAPS_SERVER_KEY` no `.env` |
| Windows (opcional) | Maps JavaScript API | referenciador: o domínio da API | `GOOGLE_MAPS_JS_KEY` no `.env` |

Defina também cotas diárias em cada API e um orçamento com alerta no Google Cloud. Configure as chaves de Android e de servidor juntas: os termos do Google não permitem mostrar os dados dele sobre outro mapa. Depois, gere um APK novo.

## 5. Processos que precisam ficar rodando

1. **Fila.** Sem ela, os códigos de verificação por e-mail não são enviados. Use o supervisor ou o systemd:
   ```
   php /caminho/EcoMap/backend/artisan queue:work --tries=3 --max-time=3600
   ```
2. **Agendador** (no cron do usuário da aplicação). Aplica a retenção de dados todos os dias às 03:30:
   ```
   * * * * * cd /caminho/EcoMap/backend && php artisan schedule:run >> /dev/null 2>&1
   ```

### Em hospedagem compartilhada

Sem supervisor e com `proc_open` bloqueado, o `schedule:run` não funciona. Cadastre no cron do painel, com o caminho do PHP 8.3:

| Quando | Comando |
|---|---|
| `* * * * *` | `php /caminho/EcoMap/backend/artisan queue:work --stop-when-empty --max-time=50 --tries=3` |
| `30 3 * * *` | `php /caminho/EcoMap/backend/artisan ecomap:apply-retention` |

A pasta pública do site (`public_html`) pode ser um link para `backend/public`, com o repositório clonado fora dela.

## 6. Atualizações (deploy automático)

Depois da primeira instalação, as atualizações entram sozinhas: o merge na `main` dispara o workflow **Deploy** (`scripts/deploy-backend.sh`). A configuração dele está em [fluxo-de-desenvolvimento.md, seção 8](fluxo-de-desenvolvimento.md#8-deploy). Enquanto a variável `DEPLOY_ENABLED` não for `true`, nada é publicado automaticamente.

## 7. Backup

Faça backup diário do banco, guardado fora do servidor, com retenção de 30 dias. Teste a restauração uma vez por mês.

```bash
mysqldump --single-transaction ecomap | gzip > ecomap-$(date +%F).sql.gz
```

### Backup automático antes de cada deploy

O `scripts/deploy-backend.sh` faz um backup do banco **antes de rodar as migrations**. Se o backup falhar, o deploy para sem migrar e a aplicação fica em manutenção. Para funcionar, crie no servidor, uma vez só, o arquivo `~/.ecomap-backup.cnf` do usuário que roda o deploy:

```ini
[mysqldump]
user=ecomap_backup
password=SENHA_DO_USUARIO_DE_BACKUP
host=127.0.0.1
```

```bash
chmod 600 ~/.ecomap-backup.cnf
```

O usuário do banco precisa só de leitura: `GRANT SELECT, SHOW VIEW, TRIGGER, LOCK TABLES, EVENT ON ecomap.* TO 'ecomap_backup'@'localhost';`.

Os arquivos ficam em `~/ecomap-backups/` (`ecomap-<data>-<commit>.sql.gz`), e só os 10 mais recentes são mantidos. Variáveis opcionais: `ECOMAP_BACKUP_DIR`, `ECOMAP_BACKUP_CNF` e `ECOMAP_BACKUP_KEEP`. Esse backup **não substitui** o backup diário fora do servidor.

## 8. Testes não usam o banco de produção

O `phpunit.xml` aponta os testes para o banco `ecomap_test`, porque eles **apagam** o banco a cada execução. Nunca rode `php artisan test` no servidor de produção.

## 9. Quando subir: avise e registre

Quem fizer a instalação ou mudar a configuração do servidor deve:

1. Preencher a tabela abaixo com a URL da API, a data e quem fez. **Sem senhas nem chaves.**
2. Abrir uma branch `docs/servidor-no-ar`, fazer o commit (`docs: registra a API no ar em <data>`) e abrir um PR.
3. Avisar a equipe no grupo com o link do PR e a URL da API, para gerar o APK e o exe apontando para ela (**Actions → Gerar APK**, com `release` e a URL em `https://`).

| Data | URL da API | Responsável | Observação |
|---|---|---|---|
| 07/12/2026 | `https://api-ecomap.educational-labs.com/api/v1` | Jhordan Leandro | Hospedagem compartilhada, PHP 8.3 e MariaDB |
