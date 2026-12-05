import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../profile/presentation/password_change_form.dart';
import 'session.dart';

/// Troca de senha obrigatória (`must_change_password`): sem acesso ao resto
/// do app até concluir. Para administradores, segue para o 2FA.
class ForcePasswordScreen extends ConsumerWidget {
  const ForcePasswordScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    final admin = user?.isAdmin ?? false;
    return EcoPage(
      title: 'Crie uma nova senha',
      showBack: false,
      leaves: true,
      trailing: TextButton(
        onPressed: () => ref.read(sessionProvider.notifier).signOut(),
        style: TextButton.styleFrom(foregroundColor: AppColors.textPrimary),
        child: const Text('Sair'),
      ),
      children: [
        NoticeBox(
          icon: PhosphorIconsRegular.lockKey,
          text: admin
              ? 'Você recebeu um perfil administrativo. Antes de continuar, crie uma senha nova com 12 caracteres ou mais. Depois, configure a verificação em duas etapas.'
              : 'Por segurança, crie uma senha nova antes de continuar.',
        ),
        const SizedBox(height: 20),
        PasswordChangeForm(
          onChanged: (message, updated) {
            showMessage(context, message);
            if (updated != null) {
              ref.read(sessionProvider.notifier).updateUser(updated);
              if (updated.needsAdminTwoFactorSetup) {
                context.go('${Routes.twoFactorSetup}?admin=1');
              }
            } else {
              ref.read(sessionProvider.notifier).refreshUser();
            }
          },
        ),
      ],
    );
  }
}
