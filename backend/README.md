# EcoMap — API

API REST em Laravel, com prefixo `/api/v1`, usada pelo aplicativo.

## Requisitos

- PHP 8.3 ou superior, com `pdo_mysql`, `mbstring`, `openssl`, `curl`, `gd`, `fileinfo`, `intl` e `zip`
- Composer 2
- **MariaDB 11+** (o mesmo da produção) ou **MySQL 8**; não use SQLite

## Rodar localmente

Crie os bancos `ecomap` (desenvolvimento) e `ecomap_test` (testes). Depois:

```bash
cd backend
composer install
cp .env.example .env
php artisan key:generate
```

Edite o `.env`: dados do banco (`DB_CONNECTION=mariadb` ou `mysql`), `CPF_HASH_KEY` e `ECOMAP_SUPER_ADMIN_*` (as instruções estão no próprio arquivo).

```bash
php artisan migrate --seed   # dados essenciais
php artisan serve            # http://127.0.0.1:8000
php artisan queue:work       # em outro terminal: envia os e-mails
```

Dados de exemplo, **fictícios** e só para desenvolvimento:

```bash
php artisan db:seed --class=DemoSeeder
```

## Antes de abrir um PR

```bash
vendor/bin/pint     # formatação
php artisan test    # usa o banco ecomap_test, que é apagado a cada execução
```

**Nunca** rode os testes nem o `DemoSeeder` em produção.

## Organização

`routes/api.php` → middleware → Form Request (validação) → Controller → Service (regras de negócio) → Model → Resource (JSON).

Publicação no servidor: [docs/servidor-api-e-banco.md](../docs/servidor-api-e-banco.md).
