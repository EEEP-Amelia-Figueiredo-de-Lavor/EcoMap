import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';

import 'app/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ProviderScope(
      // Erros aparecem na tela com "Tentar de novo"; sem novas tentativas
      // automáticas em segundo plano.
      retry: (_, _) => null,
      child: const EcoMapApp(),
    ),
  );
}
