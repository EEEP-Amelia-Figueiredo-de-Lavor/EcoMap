# EcoMap

Aplicativo de impacto social voltado à sustentabilidade, à educação ambiental e ao descarte correto de resíduos sólidos. Conecta cidadãos a pontos de coleta adequados e oferece conteúdos educativos sobre os impactos ambientais e os riscos à saúde.

Projeto social do curso **Técnico em Informática (turma 2026)** da **EEEP Amélia Figueiredo de Lavor**, em Iguatu, Ceará.

> Projeto em desenvolvimento. Os dados de exemplo usados em testes são fictícios.

## Por que existe

O projeto começou pela preocupação com o **lixo eletrônico**: pilhas, baterias, celulares e computadores não devem ir para o lixo comum. A ideia cresceu para ajudar a população a saber **o que separar, por quê e onde entregar**. O EcoMap não coleta resíduos nem substitui a coleta pública: ele informa, educa e indica os locais.

## O que o app faz

- Mostra os pontos de coleta no mapa, com filtro por tipo de resíduo e rota até o local.
- Explica como descartar cada tipo de resíduo e quais são os riscos.
- Reúne conteúdos educativos.
- Permite sugerir novos pontos, que só aparecem no mapa depois de aprovados.
- Tem área administrativa dentro do próprio app.

## Componentes

| Pasta | Componente | Tecnologia |
|---|---|---|
| `backend/` | API REST | PHP + Laravel, MariaDB ou MySQL 8 |
| `site/` | Página de divulgação | HTML, CSS e PHP simples |
| `mobile/` | Aplicativo (cidadãos e área administrativa), Android e Windows | Flutter + Dart, Google Maps (OpenStreetMap sem chave) |
| `docs/` | Documentação | — |

Como rodar: [backend](backend/README.md) e [app](mobile/README.md).

## Documentação

- **[Documentação completa: projeto social, guia de uso e código](docs/documentacao/README.md)**
- [Fluxo de desenvolvimento (branches, PRs, revisão, CI/CD)](docs/fluxo-de-desenvolvimento.md) — **leitura obrigatória antes de contribuir**
- [Modelagem do banco de dados](docs/etapa-1-modelagem-banco.md)
- [Servidor: API e banco de dados (o que sobe e como)](docs/servidor-api-e-banco.md)
- [Design do app](docs/design/README.md)

## Estado atual

- **Servidor:** só a API (`backend/`) e o banco MariaDB. O app não vai para o servidor; ele é distribuído como APK (Android) e exe (Windows).
- **Mapa:** Google Maps no Android (SDK nativo) e no Windows (página `/map-embed` do servidor), ligado no build com `--dart-define=GOOGLE_MAPS=true`. Sem isso, o app usa o OpenStreetMap via `flutter_map`. A busca de endereços passa pela API: Google quando o servidor tem a chave; senão, OpenStreetMap (`GEOCODING_PROVIDER=auto`).
- **Rotas:** o app traça a rota até o ponto de coleta (a pé, de bicicleta ou de carro) pelo Google Routes, via API e com limite diário; sem Google, pelo servidor público OSRM do FOSSGIS. Também abre a rota no Google Maps.
- **Visual:** "versão B". Barra de navegação inferior no celular e lateral no PC, fonte Barlow, tema claro e escuro e botão "Novo ponto" em destaque no início.
- **E-mail:** os códigos de verificação saem pela fila. Rode `php artisan queue:work` junto com a API.
- **Testes do backend:** usam o banco separado `ecomap_test`.

## Como contribuir

```bash
git clone https://github.com/EEEP-Amelia-Figueiredo-de-Lavor/EcoMap.git
cd EcoMap
git config core.hooksPath .githooks
git switch -c feat/minha-tarefa
```

Toda alteração entra por Pull Request, com revisão e pipeline verde. Detalhes em [docs/fluxo-de-desenvolvimento.md](docs/fluxo-de-desenvolvimento.md).

## Equipe

- Criação do projeto: turma de 2026 do 3º ano de Informática, com o time de desenvolvimento liderado por [Vicente-crlt](https://github.com/Vicente-crlt)
- Professor orientador: [jhordanleandro](https://github.com/jhordanleandro)
- Desenvolvimento: time **Técnico em Informática 2026**

