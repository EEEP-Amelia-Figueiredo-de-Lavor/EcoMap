# Fluxo de desenvolvimento — EcoMap

Como uma alteração de código sai da sua máquina e chega à produção.

**Regra central:** ninguém faz commit direto na `main`. Toda mudança passa por branch → Pull Request → CI verde → revisão e aceite do responsável → Squash and Merge → deploy automático.

```
branch feat/xyz ──push──> Pull Request ──> CI + PR Lint ──> revisão do responsável
                                                               │
                         produção <── Deploy <── CI na main <── Squash and Merge
```

---

## 1. Configuração inicial (uma vez por clone)

```bash
git clone <url-do-repositorio>
cd EcoMap
git config core.hooksPath .githooks
```

O último comando ativa os hooks locais:
- `commit-msg`: recusa commits fora do padrão Conventional Commits.
- `pre-push`: recusa push direto para a `main`.

---

## 2. Branches

Sempre a partir da `main` atualizada:

```bash
git switch main
git pull
git switch -c feat/login
```

Padrão do nome: `<tipo>/<descricao-curta>`, em minúsculas, com hífens.

| Tipo | Quando usar | Exemplo |
|---|---|---|
| `feat` | Nova funcionalidade | `feat/login` |
| `fix` | Correção de bug | `fix/api-timeout` |
| `refactor` | Mudança interna sem alterar comportamento | `refactor/collection-point-service` |
| `docs` | Documentação | `docs/api-endpoints` |
| `test` | Só testes | `test/admin-permissions` |
| `ci` / `build` | Pipeline, dependências, build | `ci/cache-composer` |
| `chore` | Manutenção geral | `chore/update-laravel` |
| `perf` / `style` / `revert` | Desempenho / formatação / reversão | `perf/map-query` |

O PR Lint recusa PRs de branches fora desse padrão.

---

## 3. Commits (Conventional Commits)

Formato: `<tipo>(<escopo>): <descrição>`

```
feat(auth): implementa login com OAuth
fix(map): corrige filtro de pontos por categoria
refactor(points): extrai validação de horários para service
docs(api): documenta endpoint de pontos de coleta
```

- **tipo:** os mesmos da tabela de branches.
- **escopo** (opcional): módulo afetado, ex.: `auth`, `map`, `points`, `admin`, `content`, `db`.
- **descrição:** no imperativo, em minúsculas, sem ponto final, até 90 caracteres no total.
- **Breaking change:** acrescente `!` antes dos dois-pontos (ex.: `feat(api)!: altera formato da resposta de pontos`) e explique no corpo do commit.

Dentro da sua branch, faça quantos commits quiser. Na `main`, todos viram **um único commit** com o título do PR (ver seção 6).

---

## 4. Pull Request

Quando terminar:

```bash
git push -u origin feat/login
```

Abra o PR no GitHub para a `main`. O template já vem preenchido com as seções; complete:

- **Título:** no padrão Conventional Commits. **É ele que vira o commit na `main`.**
- **Descrição:** o que foi feito e por quê.
- **Tarefa relacionada:** obrigatória. `Closes #12` (fecha a issue automaticamente no merge) ou o link da tarefa.
- **Como foi testado:** quais testes foram feitos e o resultado.
- **Checklist do autor:** marque os itens.

PR ainda em andamento? Abra como **Draft**. O CI roda, mas ninguém precisa revisar ainda.

Boas práticas:
- PRs pequenos e focados (idealmente até ~400 linhas alteradas). PR grande demora mais e é revisado pior.
- Uma tarefa por PR.

---

## 5. Pipeline (CI)

Roda automaticamente a cada push no PR. Só executa o que foi alterado:

| Job | Quando roda | O que faz |
|---|---|---|
| `backend` | Alterações em `backend/` | Instala dependências, `composer audit`, lint (Pint), testes em MariaDB e em MySQL 8 |
| `mobile` | Alterações em `mobile/` | Formatação (`dart format`), lint (`flutter analyze`), testes, build do APK |
| `ci-ok` | Sempre | Consolida o resultado. É o check exigido para o merge. |
| `pr-lint` | Sempre | Valida nome da branch, título do PR e vínculo com a tarefa |

**CI vermelho = merge bloqueado.** Para ver o erro: aba *Checks* do PR → job com ✗ → passo com falha.

Para rodar o mesmo localmente antes do push:

```bash
# Backend
cd backend
vendor/bin/pint          # corrige a formatação
php artisan test

# Mobile
cd mobile
dart format .
flutter analyze
flutter test
```

---

## 6. Code Review

Quem revisa e aceita os PRs é o **responsável pelo projeto**. Não é exigida a aprovação de uma segunda pessoa: o responsável pode aceitar inclusive os PRs que ele mesmo abriu.

Regras (aplicadas pelo GitHub, não dá para pular):
- **Toda mudança entra por PR**, nunca por push direto na `main`.
- **CI verde** (`ci-ok` e `pr-lint`) e branch atualizada com a `main`.
- **Todas as conversas precisam estar resolvidas** antes do merge.
- Valem também para administradores do repositório.

Mesmo sem aprovação obrigatória, o responsável revisa o PR com o checklist abaixo antes de aceitar.

### Para o revisor

Use o **Checklist do revisor** do template. Em especial:

- **Qualidade:** dá para entender o código sem explicação do autor? Responsabilidades separadas (controller fino, regra de negócio em service)?
- **Segurança:**
  - Toda entrada validada (Form Request no Laravel)?
  - Autorização verificada (o usuário/admin pode fazer isso)?
  - Nada de SQL concatenado, `$request->all()` em `create()`/`update()`, ou HTML não escapado?
  - Nenhum segredo no código?
- **LGPD:** dados pessoais aparecem em log, resposta da API ou mensagem de erro sem necessidade?
- **Banco:** migration roda sem perder dados existentes em produção? Tem `down()`?
- **Testes:** cobrem o caminho feliz e os casos de erro?

Como comentar:
- Seja específico e explique o motivo.
- Diferencie o que bloqueia do que é sugestão: prefixe sugestões com `nit:` (detalhe) ou `sugestão:`.
- Use **Request changes** só para o que realmente impede o merge.

Prazo de referência: primeira revisão em até 1 dia útil.

---

## 7. Merge

Com CI verde e conversas resolvidas, o botão **Squash and merge** fica disponível para o responsável (é a única opção habilitada).

1. Confira se o título do commit (= título do PR) está correto.
2. Clique em **Squash and merge**.
3. A branch é apagada automaticamente.

Se o GitHub pedir para atualizar a branch (*"This branch is out-of-date"*), clique em **Update branch** e espere o CI rodar de novo.

---

## 8. Deploy

Depois do merge, o CI roda na `main`. Se passar, o workflow **Deploy** publica o backend automaticamente no servidor:

1. Coloca o Laravel em modo de manutenção.
2. Atualiza o código para o commit do merge.
3. `composer install --no-dev`, backup do banco, `migrate --force`, caches, reinício das filas.
4. Tira do modo de manutenção.

Acompanhe em **Actions → Deploy**. Só um deploy roda por vez. Commits que não alteram `backend/` nem `site/` não disparam deploy.

**App mobile:** a publicação na Play Store/App Store **não** é automática por enquanto. O CI apenas garante que o app compila.

**APK de teste:** em **Actions → Gerar APK → Run workflow**, informe a URL da API e o tipo de build. O APK fica em *Artifacts* na página da execução por 14 dias. Use `debug` para uma API em HTTP (ex.: o PC da rede local) e `release` para uma API em HTTPS.

### Configuração (uma vez, pelo responsável do repositório)

Em **Settings → Secrets and variables → Actions**:

| Tipo | Nome | Valor |
|---|---|---|
| Variable | `DEPLOY_ENABLED` | `true` para ligar o deploy automático. Enquanto não existir, o deploy não roda. |
| Variable | `DEPLOY_HOST` | Endereço do servidor |
| Variable | `DEPLOY_USER` | Usuário SSH de deploy (sem privilégio de root) |
| Variable | `DEPLOY_PATH` | Diretório do clone do repositório no servidor |
| Variable | `DEPLOY_PORT` | Porta SSH. Opcional; o padrão é `22`. |
| Variable | `DEPLOY_PHP` | Caminho do PHP 8.3 no servidor, se o `php` do SSH for de outra versão. Opcional. |
| Variable | `DEPLOY_SITE_PATH` | Pasta pública da página de divulgação (`site/`). Opcional. |
| Secret | `DEPLOY_SSH_KEY` | Chave SSH privada exclusiva para deploy |
| Secret | `DEPLOY_KNOWN_HOSTS` | Saída de `ssh-keyscan -p <porta> <servidor>`, conferida manualmente |

No servidor:
- O repositório deve estar clonado em `DEPLOY_PATH`, com acesso de leitura ao GitHub (deploy key somente leitura).
- `backend/.env` de produção criado manualmente. **Nunca** vai para o repositório.
- PHP 8.3, Composer e MariaDB (ou MySQL 8) instalados.

Os secrets do deploy ficam no environment **production** (**Settings → Environments**), restrito à branch `main` e com *Required reviewers*. Assim, quem tem apenas permissão de escrita não consegue usar a chave sem aprovação.

### Rollback

Se um deploy falhar, a aplicação **fica em modo de manutenção** e o job aparece em vermelho. Duas saídas:

1. **Preferida — reverter pelo fluxo normal:** no PR que causou o problema, clique em **Revert**. Isso cria um PR de reversão, que passa por CI e revisão e dispara um novo deploy.
2. **Emergência — publicar um commit anterior:** **Actions → Deploy → Run workflow**, informando o SHA do último commit bom.

Atenção: nenhuma das duas desfaz migrations já executadas. Se o problema estiver numa migration, a correção é uma nova migration.

Antes de migrar, o deploy salva um backup do banco em `~/ecomap-backups/` no servidor (configuração em [servidor-api-e-banco.md, seção 7](servidor-api-e-banco.md#7-backup)). Se uma migration estragar dados, restaure o backup daquele deploy com a aplicação em manutenção:

```bash
gunzip -c ~/ecomap-backups/ecomap-<data>-<commit>.sql.gz | mysql ecomap
```

---

## 9. Correção urgente (hotfix)

Mesmo fluxo, sem atalhos: branch `fix/...`, PR, revisão e CI. Peça revisão prioritária à equipe. A proteção da `main` vale para todos, inclusive administradores.

---

## 10. Arquivos deste fluxo

| Arquivo | Função |
|---|---|
| `.github/workflows/ci.yml` | Pipeline: build, lint e testes do backend e do mobile |
| `.github/workflows/pr-lint.yml` | Valida branch, título e vínculo com a tarefa |
| `.github/workflows/deploy.yml` | Deploy automático após merge na `main` |
| `.github/pull_request_template.md` | Template de PR com checklists |
| `.githooks/commit-msg` | Valida mensagens de commit localmente |
| `.githooks/pre-push` | Bloqueia push direto para a `main` localmente |
| `scripts/deploy-backend.sh` | Passos executados no servidor durante o deploy |
| `scripts/setup-github-repo.sh` | Aplica a proteção da `main` e a estratégia de merge no GitHub |
| `.gitattributes` | Garante fim de linha LF em scripts e hooks |
