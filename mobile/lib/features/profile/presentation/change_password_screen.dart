import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../auth/presentation/session.dart';
import 'password_change_form.dart';

class ChangePasswordScreen extends ConsumerWidget {
  const ChangePasswordScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return EcoPage(
      title: 'Alterar senha',
      children: [
        PasswordChangeForm(
          onChanged: (message, user) {
            if (user != null) {
              ref.read(sessionProvider.notifier).updateUser(user);
            }
            showMessage(context, message);
            context.pop();
          },
        ),
      ],
    );
  }
}
