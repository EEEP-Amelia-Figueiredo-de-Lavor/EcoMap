import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../auth/presentation/session.dart';
import '../data/account_repository.dart';

/// "Excluir sua conta" (seção 7.8).
class DeleteAccountScreen extends ConsumerStatefulWidget {
  const DeleteAccountScreen({super.key});

  @override
  ConsumerState<DeleteAccountScreen> createState() =>
      _DeleteAccountScreenState();
}

class _DeleteAccountScreenState extends ConsumerState<DeleteAccountScreen> {
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Digite sua senha para confirmar.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final message = await ref
          .read(accountRepositoryProvider)
          .deleteAccount(_password.text);
      await ref
          .read(sessionProvider.notifier)
          .signOut(callApi: false, message: message);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _error = e.fieldError('password') ?? e.userMessage);
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return EcoPage(
      title: 'Excluir sua conta',
      children: [
        const Text(
          'Seus dados pessoais serão apagados. Os pontos que você sugeriu e já foram aprovados continuam no mapa, sem o seu nome. Sugestões em avaliação serão canceladas. Essa ação não pode ser desfeita.',
          style: AppText.reading,
        ),
        const SizedBox(height: 24),
        PillField(
          label: 'Digite sua senha para confirmar:',
          controller: _password,
          password: true,
          errorText: _error,
        ),
        const SizedBox(height: 28),
        PillButton(
          label: 'Cancelar',
          expand: true,
          onPressed: () => context.pop(),
        ),
        const SizedBox(height: 14),
        Center(
          child: PillButton(
            label: 'Excluir conta',
            compact: true,
            variant: PillVariant.danger,
            loading: _loading,
            onPressed: _delete,
          ),
        ),
      ],
    );
  }
}
