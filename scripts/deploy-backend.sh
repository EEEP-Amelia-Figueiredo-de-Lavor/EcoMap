#!/usr/bin/env bash
# Executado NO SERVIDOR, via SSH, pelo workflow .github/workflows/deploy.yml.
# Uso: deploy-backend.sh <diretorio-do-repositorio> <sha-do-commit>
#
# Em caso de falha, a aplicação PERMANECE em modo de manutenção e o job
# fica vermelho no GitHub. Ver "Rollback" em docs/fluxo-de-desenvolvimento.md.

set -euo pipefail

# Em hospedagem compartilhada o "php" do SSH pode ser de outra versão:
# ECOMAP_PHP aponta o binário certo (ex.: /opt/alt/php83/usr/bin/php).
PHP="${ECOMAP_PHP:-php}"
if [ -n "${ECOMAP_PHP:-}" ]; then
  COMPOSER=("$PHP" "$(command -v composer2 || command -v composer)")
else
  COMPOSER=(composer)
fi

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
"$PHP" artisan down --retry=60 || true   # pode falhar no primeiro deploy

echo "==> Dependências"
# --no-scripts: os scripts do Composer precisam de proc_open, bloqueado em
# várias hospedagens. O package:discover é rodado logo em seguida.
"${COMPOSER[@]}" install --no-dev --no-interaction --prefer-dist --optimize-autoloader --no-scripts
"$PHP" artisan package:discover

echo "==> Backup do banco antes das migrations"
# Credenciais do banco ficam num arquivo do servidor (nunca no repositório):
#   [mysqldump]
#   user=...
#   password=...
#   host=127.0.0.1
# Caminho padrão: ~/.ecomap-backup.cnf (chmod 600). Pode mudar com ECOMAP_BACKUP_CNF.
BACKUP_DIR="${ECOMAP_BACKUP_DIR:-$HOME/ecomap-backups}"
BACKUP_CNF="${ECOMAP_BACKUP_CNF:-$HOME/.ecomap-backup.cnf}"
BACKUP_KEEP="${ECOMAP_BACKUP_KEEP:-10}"
DB_NAME="$(grep -E '^DB_DATABASE=' .env | tail -n 1 | cut -d= -f2- | tr -d "\"' \r")"

if [ -z "$DB_NAME" ]; then
  echo "DB_DATABASE não encontrado em backend/.env; deploy interrompido sem migrar." >&2
  exit 1
fi
if [ ! -r "$BACKUP_CNF" ]; then
  echo "Arquivo de credenciais do backup não encontrado: $BACKUP_CNF; deploy interrompido sem migrar." >&2
  exit 1
fi

umask 077
mkdir -p "$BACKUP_DIR"
BACKUP_FILE="$BACKUP_DIR/ecomap-$(date +%Y%m%d-%H%M%S)-${SHA:0:7}.sql.gz"
# No MariaDB o utilitário se chama mariadb-dump (também lê a seção [mysqldump]).
DUMP_BIN="$(command -v mariadb-dump || command -v mysqldump || true)"
if [ -z "$DUMP_BIN" ]; then
  echo "mariadb-dump/mysqldump não encontrado; deploy interrompido sem migrar." >&2
  exit 1
fi
# Grava em .part e só renomeia se o dump terminou bem: um backup pela metade
# nunca entra na rotação nem passa por backup válido.
"$DUMP_BIN" --defaults-extra-file="$BACKUP_CNF" --single-transaction --routines --triggers "$DB_NAME" | gzip > "$BACKUP_FILE.part"
gzip -t "$BACKUP_FILE.part"
mv "$BACKUP_FILE.part" "$BACKUP_FILE"
echo "    salvo em $BACKUP_FILE"

# Mantém só os backups de deploy mais recentes.
ls -1t "$BACKUP_DIR"/ecomap-*.sql.gz 2>/dev/null | tail -n +"$((BACKUP_KEEP + 1))" | xargs -r rm --

echo "==> Migrations"
"$PHP" artisan migrate --force

echo "==> Caches"
"$PHP" artisan config:cache
"$PHP" artisan route:cache
"$PHP" artisan view:cache

echo "==> Reiniciando filas"
"$PHP" artisan queue:restart

"$PHP" artisan up

# Página de divulgação (opcional): copia site/ para a pasta pública indicada.
if [ -n "${ECOMAP_SITE_DIR:-}" ]; then
  echo "==> Página de divulgação"
  cp -R ../site/. "$ECOMAP_SITE_DIR"/
  # O servidor pode criar arquivos novos só com acesso do dono; o site precisa ser legível.
  chmod -R u=rwX,go=rX "$ECOMAP_SITE_DIR"
  rm -f "$ECOMAP_SITE_DIR/README.md"
fi
echo "==> Deploy de $SHA concluído"
