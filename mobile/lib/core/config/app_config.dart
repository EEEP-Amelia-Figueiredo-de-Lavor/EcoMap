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

  /// Nome amigável do aparelho, enviado no login (lista "Aparelhos conectados").
  static const String deviceLabelOverride = String.fromEnvironment(
    'DEVICE_NAME',
  );
}
