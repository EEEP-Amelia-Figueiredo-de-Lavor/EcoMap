## Descrição

<!-- O que foi feito e por quê. Seja objetivo. -->

## Tarefa relacionada

<!-- Obrigatório (o PR Lint verifica). Ex.: "Closes #12" ou o link da tarefa. -->

## Tipo de mudança

- [ ] `feat` — nova funcionalidade
- [ ] `fix` — correção de bug
- [ ] `refactor` — refatoração sem mudança de comportamento
- [ ] `docs` / `test` / `ci` / `build` / `chore` — outros
- [ ] **Breaking change** — quebra compatibilidade (API, banco, app)

## Como foi testado

<!-- Descreva os testes realizados: o que foi testado, como e o resultado. -->

- [ ] Testes automatizados adicionados ou atualizados
- [ ] Testado manualmente (descreva acima)

## Checklist do autor

- [ ] Branch no padrão `<tipo>/<descricao>` e título no padrão `<tipo>(<escopo>): <descrição>`
- [ ] Pipeline (CI) verde
- [ ] Nenhum segredo, chave de API ou arquivo `.env` no código
- [ ] Migrations com `down()` funcional e testadas
- [ ] Dados pessoais tratados conforme a LGPD (coleta mínima, sem exposição em logs ou respostas da API)
- [ ] Documentação atualizada, se aplicável

## Checklist do revisor

- [ ] **Qualidade:** código legível, sem duplicação, responsabilidades bem separadas
- [ ] **Segurança:** validação de entrada, autorização (permissões), sem SQL injection, XSS ou mass assignment
- [ ] **Boas práticas:** segue os padrões do projeto e as convenções do Laravel/Flutter
- [ ] **Testes:** cobrem os cenários principais e os de erro
- [ ] **Banco:** migrations seguras para dados existentes em produção

## Capturas de tela

<!-- Se houver mudança visual no app (inclusive na área administrativa). Remova a seção se não se aplicar. -->
