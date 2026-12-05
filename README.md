# EcoMap

Aplicativo de impacto social voltado à sustentabilidade, à educação ambiental e ao descarte correto de resíduos sólidos. Conecta cidadãos a pontos de coleta adequados e oferece conteúdos educativos sobre os impactos ambientais e os riscos à saúde.

> Projeto em desenvolvimento. Os dados de exemplo usados em testes são fictícios.

## Componentes

| Pasta | Componente | Tecnologia |
|---|---|---|
| `backend/` | API REST | PHP + Laravel, MySQL 8 |
| `mobile/` | Aplicativo (cidadãos e área administrativa) | Flutter + Dart, Google Maps SDK |
| `docs/` | Documentação | — |

## Documentação

- [Fluxo de desenvolvimento (branches, PRs, revisão, CI/CD)](docs/fluxo-de-desenvolvimento.md) — **leitura obrigatória antes de contribuir**
- [Modelagem do banco de dados](docs/etapa-1-modelagem-banco.md)

## Como contribuir

```bash
git clone https://github.com/Vicente-crlt/EcoMap.git
cd EcoMap
git config core.hooksPath .githooks
git switch -c feat/minha-tarefa
```

Toda alteração entra por Pull Request, com revisão e pipeline verde. Detalhes em [docs/fluxo-de-desenvolvimento.md](docs/fluxo-de-desenvolvimento.md).
