#!/usr/bin/env bash
# Executado NO SERVIDOR, via SSH, pelo workflow .github/workflows/deploy.yml.
# Uso: deploy-backend.sh <diretorio-do-repositorio> <sha-do-commit>
#
# Em caso de falha, a aplicação PERMANECE em modo de manutenção e o job
# fica vermelho no GitHub. Ver "Rollback" em docs/fluxo-de-desenvolvimento.md.

set -euo pipefail

APP_DIR="${1:?informe o diretório do repositório}"
SHA="${2:?informe o commit}"

if ! [[ "$SHA" =~ ^[0-9a-f]{7,40}$ ]]; then
  echo "SHA inválido: $SHA" >&2
  exit 1
fi

cd "$APP_DIR"
echo "==> Atualizando código para $SHA"
git fetch --quiet origin main
git checkout --quiet --force "$SHA"

cd backend

echo "==> Modo de manutenção"
php artisan down --retry=60 || true   # pode falhar no primeiro deploy

echo "==> Dependências"
composer install --no-dev --no-interaction --prefer-dist --optimize-autoloader

echo "==> Migrations"
php artisan migrate --force

echo "==> Caches"
php artisan config:cache
php artisan route:cache
php artisan view:cache

echo "==> Reiniciando filas"
php artisan queue:restart

php artisan up
echo "==> Deploy de $SHA concluído"
