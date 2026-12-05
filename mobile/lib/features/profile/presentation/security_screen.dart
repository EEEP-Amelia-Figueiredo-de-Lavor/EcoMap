import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/layout.dart';
import '../../auth/presentation/session.dart';

/// "Segurança": senha, aparelhos conectados e verificação em duas etapas.
class SecurityScreen extends ConsumerWidget {
  const SecurityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    final enabled = user?.twoFactorEnabled ?? false;
    return EcoPage(
      title: 'Segurança',
      children: [
        MenuRow(
          icon: PhosphorIconsRegular.password,
          label: 'Alterar senha',
          subtitle: (user?.isAdmin ?? false)
              ? 'Mínimo de 12 caracteres'
              : 'Mínimo de 8 caracteres',
          onTap: () => context.push(Routes.changePassword),
        ),
        const ThinDivider(),
        MenuRow(
          icon: PhosphorIconsRegular.devices,
          label: 'Aparelhos conectados',
          onTap: () => context.push(Routes.devices),
        ),
        const ThinDivider(),
        MenuRow(
          icon: PhosphorIconsRegular.shieldCheck,
          label: 'Verificação em duas etapas',
          subtitle: enabled ? 'Ativada' : 'Desativada',
          trailing: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Icon(
              enabled
                  ? PhosphorIconsBold.checkCircle
                  : PhosphorIconsRegular.circle,
              color: enabled ? AppColors.link : AppColors.iconMuted,
              size: 20,
            ),
          ),
          onTap: () => context.push(Routes.twoFactorSetup),
        ),
        const SizedBox(height: 20),
        const Text(
          'Ao trocar a senha, os outros aparelhos conectados são desconectados.',
          style: AppText.muted,
        ),
      ],
    );
  }
}
