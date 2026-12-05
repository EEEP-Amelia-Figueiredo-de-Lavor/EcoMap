import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../map/geo.dart';
import '../widgets/feedback.dart';

/// Abre um site no navegador do sistema (nunca em WebView do app).
/// Só http(s); o resto é ignorado.
Future<void> openExternalUrl(BuildContext context, String url) async {
  var uri = Uri.tryParse(url.trim());
  if (uri != null && uri.scheme.isEmpty) uri = Uri.tryParse('https://$url');
  if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) {
    showMessage(context, 'Este link não pode ser aberto.');
    return;
  }
  await _launch(context, uri);
}

Future<void> callPhone(BuildContext context, String phone) async {
  final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
  await _launch(context, Uri(scheme: 'tel', path: digits));
}

/// Rotas no app de mapas (Google Maps no navegador/app).
Future<void> openDirections(BuildContext context, GeoPoint to) async {
  final uri = Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    'destination': '${to.lat},${to.lng}',
  });
  await _launch(context, uri);
}

Future<void> _launch(BuildContext context, Uri uri) async {
  try {
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      showMessage(context, 'Não foi possível abrir neste aparelho.');
    }
  } catch (_) {
    if (context.mounted) {
      showMessage(context, 'Não foi possível abrir neste aparelho.');
    }
  }
}
