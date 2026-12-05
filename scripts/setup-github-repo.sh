#!/usr/bin/env bash
# Aplica no GitHub as regras de merge e a proteção da branch main.
# Uso: scripts/setup-github-repo.sh <dono>/<repositorio>
#
# Requisitos:
#   - GitHub CLI autenticado (gh auth login) com permissão de administrador no repositório.
#   - O repositório já deve ter a branch main e ter rodado o CI ao menos uma vez
#     (para os checks "ci-ok" e "pr-lint" existirem).
#   - Repositório privado: branch protection exige plano GitHub Pro/Team/Enterprise.
#     No plano gratuito, só funciona em repositório público.

set -euo pipefail

REPO="${1:?Uso: $0 <dono>/<repositorio>}"

echo "==> Estratégia de merge: somente Squash and Merge"
gh api -X PATCH "repos/$REPO" \
  -F allow_squash_merge=true \
  -F allow_merge_commit=false \
  -F allow_rebase_merge=false \
  -F delete_branch_on_merge=true \
  -f squash_merge_commit_title=PR_TITLE \
  -f squash_merge_commit_message=COMMIT_MESSAGES \
  > /dev/null

echo "==> Proteção da branch main"
gh api -X PUT "repos/$REPO/branches/main/protection" --input - > /dev/null <<'JSON'
{
  "required_status_checks": {
    "strict": true,
    "contexts": ["ci-ok", "pr-lint"]
  },
  "enforce_admins": true,
  "required_pull_request_reviews": {
    "required_approving_review_count": 0,
    "dismiss_stale_reviews": false,
    "require_code_owner_reviews": false,
    "require_last_push_approval": false
  },
  "restrictions": null,
  "required_linear_history": true,
  "required_conversation_resolution": true,
  "allow_force_pushes": false,
  "allow_deletions": false
}
JSON

echo "==> Ambiente de deploy 'production'"
gh api -X PUT "repos/$REPO/environments/production" > /dev/null

echo "Concluído. Confira em: https://github.com/$REPO/settings/branches"
