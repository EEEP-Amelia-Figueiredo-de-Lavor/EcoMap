import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'config/app_config.dart';
import 'network/api_client.dart';
import 'storage/token_store.dart';

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

/// Nome do aparelho mostrado em "Aparelhos conectados".
final deviceNameProvider = Provider<String>((ref) {
  if (AppConfig.deviceLabelOverride.isNotEmpty) {
    return AppConfig.deviceLabelOverride;
  }
  if (kIsWeb) return 'Navegador';
  try {
    if (Platform.isWindows) return 'Windows (${Platform.localHostname})';
    if (Platform.isAndroid) return 'Celular Android';
  } catch (_) {}
  return 'Aparelho';
});
