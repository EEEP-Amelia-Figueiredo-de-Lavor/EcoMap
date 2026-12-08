# EcoMap — App

Aplicativo Flutter para **Android** e **Windows**, usado por cidadãos e administradores.

## Requisitos

- Flutter com Dart 3.14.2 ou superior (veja `pubspec.yaml`)
- A API rodando (veja [backend/README.md](../backend/README.md))

## Rodar

```bash
cd mobile
flutter pub get
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1
```

No **emulador Android**, use `http://10.0.2.2:8000/api/v1`, que aponta para o seu computador.

## Configurações de build (`--dart-define`)

| Nome | Para que serve |
|---|---|
| `API_BASE_URL` | Endereço da API |
| `MAP_TILE_URL` | Provedor das imagens do mapa (padrão: OpenStreetMap) |
| `ROUTING_URL` | Serviço de cálculo de rotas (padrão: OSRM público) |
| `GOOGLE_MAPS` | `true` usa o Google Maps no mapa e nas rotas (exige `MAPS_API_KEY` e as chaves no servidor) |

Os servidores públicos do OpenStreetMap e do OSRM são próprios para **uso leve**. Se o app ganhar muitos usuários, escolha um provedor com plano próprio. Detalhes em `lib/core/config/app_config.dart`.

## Antes de abrir um PR

```bash
dart format .
flutter analyze
flutter test
```

## Organização

`lib/app` (rotas), `lib/core` (rede, mapa, tema, componentes) e `lib/features` (uma pasta por funcionalidade, com `data`, `domain` e `presentation`).

## APK de teste

No GitHub: **Actions → Gerar APK → Run workflow**.
