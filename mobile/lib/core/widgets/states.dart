import 'package:flutter/material.dart';

import '../../core/theme/eco_icons.dart';

import '../network/api_exception.dart';
import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import 'pill_button.dart';

/// Carregando: indicador circular `primary` + texto (sem esqueletos).
class LoadingMessage extends StatelessWidget {
  const LoadingMessage({super.key, this.text = 'Carregando…'});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(
              width: 36,
              height: 36,
              child: CircularProgressIndicator(strokeWidth: 3.5),
            ),
            const SizedBox(height: 14),
            Text(text, style: AppText.bodyText, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

/// Mensagem de estado (vazio, erro, sem conexão) com ação opcional.
class StateMessage extends StatelessWidget {
  const StateMessage({
    super.key,
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.secondary,
    this.iconColor = AppColors.iconMuted,
  });

  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? secondary;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: iconColor),
            const SizedBox(height: 14),
            Text(
              message,
              style: AppText.bodyText.copyWith(fontSize: 16),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 20),
              PillButton(label: actionLabel!, onPressed: onAction),
            ],
            if (secondary != null) ...[const SizedBox(height: 8), secondary!],
          ],
        ),
      ),
    );
  }
}

/// Erro de carregamento com "TENTAR DE NOVO" (sem códigos técnicos).
class ErrorMessage extends StatelessWidget {
  const ErrorMessage({super.key, required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final network = error is ApiException && (error as ApiException).isNetwork;
    return StateMessage(
      icon: network
          ? PhosphorIconsRegular.wifiSlash
          : PhosphorIconsRegular.warningCircle,
      message: friendlyError(error),
      actionLabel: 'Tentar de novo',
      onAction: onRetry,
    );
  }
}
