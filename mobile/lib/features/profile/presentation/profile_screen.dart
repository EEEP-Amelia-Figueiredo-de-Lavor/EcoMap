import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/b_shell.dart';
import '../../../core/widgets/layout.dart';
import '../../auth/presentation/session.dart';

/// "Meu perfil" (seção 7.5).
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    if (user == null) return const SizedBox.shrink();
    return BShell(
      current: BDestination.profile,
      child: EcoPage(
        showBack: false,
        title: 'Meu perfil',
        children: [
          Row(
            children: [
              InitialAvatar(name: user.name, size: 84),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user.name, style: AppText.sectionTitle),
                    if (user.isAdmin && user.roleName != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Row(
                          children: [
                            Icon(
                              PhosphorIconsRegular.shieldCheck,
                              size: 16,
                              color: context.eco.primary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                user.roleName!,
                                style: AppText.small.copyWith(
                                  color: context.eco.primary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(user.email, style: AppText.bodyText),
                    if (user.cpfMasked != null)
                      Text('CPF ${user.cpfMasked}', style: context.mutedText),
                  ],
                ),
              ),
            ],
          ),
          if (!user.emailVerified) ...[
            const SizedBox(height: 18),
            NoticeBox(
              icon: PhosphorIconsRegular.envelopeSimple,
              color: context.eco.danger,
              text: 'Seu e-mail ainda não foi confirmado.',
              action: Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: () => context.push(Routes.verifyEmail),
                  child: const Text('Confirmar agora'),
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          const ThinDivider(),
          MenuRow(
            icon: PhosphorIconsRegular.userCircle,
            label: 'Editar meus dados',
            onTap: () => context.push(Routes.editProfile),
          ),
          MenuRow(
            icon: PhosphorIconsRegular.lockKey,
            label: 'Segurança',
            subtitle:
                'Senha, aparelhos conectados e verificação em duas etapas',
            onTap: () => context.push(Routes.security),
          ),
          MenuRow(
            icon: PhosphorIconsRegular.mapPinPlus,
            label: 'Minhas sugestões',
            onTap: () => context.push(Routes.suggestions),
          ),
          MenuRow(
            icon: PhosphorIconsRegular.fingerprint,
            label: 'Privacidade e dados',
            onTap: () => context.push(Routes.privacy),
          ),
          MenuRow(
            icon: PhosphorIconsRegular.bookOpenText,
            label: 'Aprenda a descartar',
            onTap: () => context.push(Routes.learn),
          ),
          if (user.isAdmin) ...[
            const ThinDivider(),
            MenuRow(
              icon: PhosphorIconsRegular.shieldCheck,
              label: 'Área administrativa',
              onTap: () => context.push(Routes.admin),
            ),
          ],
          const ThinDivider(),
          MenuRow(
            icon: PhosphorIconsRegular.signOut,
            label: 'Sair',
            showChevron: false,
            onTap: () async {
              final ok = await confirmAction(
                context,
                title: 'Sair da conta',
                message: 'Você vai precisar entrar de novo neste aparelho.',
                confirmLabel: 'Sair',
              );
              if (ok) {
                await ref
                    .read(sessionProvider.notifier)
                    .signOut(message: 'Você saiu da sua conta.');
              }
            },
          ),
          const SizedBox(height: 40),
          Center(
            child: TextButton(
              onPressed: () => context.push(Routes.deleteAccount),
              style: TextButton.styleFrom(foregroundColor: context.eco.danger),
              child: const Text('Excluir minha conta'),
            ),
          ),
        ],
      ),
    );
  }
}
