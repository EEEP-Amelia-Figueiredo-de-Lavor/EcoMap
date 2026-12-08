/// Configuração recebida no build via `--dart-define`. Nada sensível no código.
///
/// Exemplo (emulador Android contra o backend local):
/// `flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1`
class AppConfig {
  const AppConfig._();

  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000/api/v1',
  );

  /// Página do mapa usada pelo WebView no Windows. Por padrão, a mesma origem
  /// da API, no caminho `/map-embed`.
  static const String _mapEmbedOverride = String.fromEnvironment(
    'MAP_EMBED_URL',
  );

  static Uri get mapEmbedUri {
    if (_mapEmbedOverride.isNotEmpty) return Uri.parse(_mapEmbedOverride);
    final api = Uri.parse(apiBaseUrl);
    return api.replace(path: '/map-embed', query: null);
  }

  /// Modelo de URL dos blocos do mapa (formato `{z}/{x}/{y}`). O padrão usa
  /// os servidores públicos do OpenStreetMap, próprios para uso leve; em
  /// produção, aponte para um provedor com plano próprio (MapTiler, Stadia...).
  static const String mapTileUrl = String.fromEnvironment(
    'MAP_TILE_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );

  /// Modelo de URL do cálculo de rotas (API do OSRM). `{mode}` vira `foot`,
  /// `bike` ou `car` e `{coords}` vira `lng,lat;lng,lat`. O padrão são os
  /// servidores públicos da FOSSGIS (os mesmos do openstreetmap.org), sem
  /// chave e próprios para uso leve; em produção, use um OSRM próprio ou um
  /// provedor com plano.
  static const String routingUrl = String.fromEnvironment(
    'ROUTING_URL',
    defaultValue: 'https://routing.openstreetmap.de/routed-{mode}/route/v1/driving/{coords}',
  );

  /// Liga o Google Maps (mapa e rotas) no Android e no Windows. Exige as chaves
  /// no build (`MAPS_API_KEY`) e no servidor; sem isso, usa o OpenStreetMap.
  static const bool useGoogleMaps = bool.fromEnvironment('GOOGLE_MAPS');

  /// Nome amigável do aparelho, enviado no login (lista "Aparelhos conectados").
  static const String deviceLabelOverride = String.fromEnvironment(
    'DEVICE_NAME',
  );
}
