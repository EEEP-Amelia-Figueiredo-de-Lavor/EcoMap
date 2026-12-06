import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/states.dart';
import '../data/account_repository.dart';

/// "Aparelhos conectados": cada token de acesso (um por aparelho).
class DevicesScreen extends ConsumerWidget {
  const DevicesScreen({super.key});

  Future<void> _disconnect(
    BuildContext context,
    WidgetRef ref,
    Device device,
  ) async {
    final ok = await confirmAction(
      context,
      title: 'Desconectar aparelho',
      message: '"${device.name}" vai precisar entrar de novo.',
      confirmLabel: 'Desconectar',
      destructive: true,
    );
    if (!ok) return;
    try {
      await ref.read(accountRepositoryProvider).disconnectDevice(device.uuid);
      ref.invalidate(devicesProvider);
      if (context.mounted) showMessage(context, 'Aparelho desconectado.');
    } on ApiException catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _disconnectOthers(BuildContext context, WidgetRef ref) async {
    final ok = await confirmAction(
      context,
      title: 'Desconectar todos os outros',
      message: 'Só este aparelho continuará conectado.',
      confirmLabel: 'Desconectar',
      destructive: true,
    );
    if (!ok) return;
    try {
      final message = await ref
          .read(accountRepositoryProvider)
          .disconnectOthers();
      ref.invalidate(devicesProvider);
      if (context.mounted) showMessage(context, message);
    } on ApiException catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devices = ref.watch(devicesProvider);
    return EcoPage(
      title: 'Aparelhos conectados',
      titleStyle: AppText.sectionTitle,
      children: [
        devices.when(
          loading: () => const LoadingMessage(),
          error: (e, _) => ErrorMessage(
            error: e,
            onRetry: () => ref.invalidate(devicesProvider),
          ),
          data: (list) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final d in list) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Icon(
                        d.name.toLowerCase().contains('windows')
                            ? PhosphorIconsRegular.desktop
                            : PhosphorIconsRegular.deviceMobile,
                        color: context.eco.primary,
                        size: 28,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(d.name, style: AppText.label),
                            Text(
                              d.isCurrent
                                  ? 'Este aparelho'
                                  : 'último uso ${Dates.relative(d.lastUsedAt ?? d.createdAt)}',
                              style: d.isCurrent
                                  ? AppText.small.copyWith(
                                      color: context.eco.primary,
                                    )
                                  : context.mutedText,
                            ),
                          ],
                        ),
                      ),
                      if (!d.isCurrent)
                        TextButton(
                          onPressed: () => _disconnect(context, ref, d),
                          style: TextButton.styleFrom(
                            foregroundColor: context.eco.danger,
                          ),
                          child: const Text('Desconectar'),
                        ),
                    ],
                  ),
                ),
                const ThinDivider(),
              ],
              if (list.where((d) => !d.isCurrent).isNotEmpty) ...[
                const SizedBox(height: 24),
                Center(
                  child: PillButton(
                    label: 'Desconectar todos os outros',
                    variant: PillVariant.dangerOutline,
                    compact: true,
                    uppercase: false,
                    onPressed: () => _disconnectOthers(context, ref),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
