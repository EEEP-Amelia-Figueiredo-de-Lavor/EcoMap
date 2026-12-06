import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../data/account_repository.dart';

/// Painel "Confirme sua senha para continuar". Devolve `true` se confirmada
/// (vale 10 minutos no servidor).
Future<bool> askPasswordConfirmation(
  BuildContext context,
  WidgetRef ref,
) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _ConfirmSheet(),
  );
  return result ?? false;
}

/// Executa [action]; se o servidor pedir a senha (423), abre o painel e
/// tenta de novo. Erros vão para a tela; devolve `null` se não concluiu.
Future<T?> runSensitive<T>(
  BuildContext context,
  WidgetRef ref,
  Future<T> Function() action,
) async {
  try {
    return await action();
  } on ApiException catch (e) {
    if (!e.needsPasswordConfirmation) {
      if (context.mounted) showError(context, e);
      return null;
    }
    if (!context.mounted) return null;
    final ok = await askPasswordConfirmation(context, ref);
    if (!ok || !context.mounted) return null;
    try {
      return await action();
    } on ApiException catch (e2) {
      if (context.mounted) showError(context, e2);
      return null;
    }
  }
}

class _ConfirmSheet extends ConsumerStatefulWidget {
  const _ConfirmSheet();

  @override
  ConsumerState<_ConfirmSheet> createState() => _ConfirmSheetState();
}

class _ConfirmSheetState extends ConsumerState<_ConfirmSheet> {
  final _password = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_password.text.isEmpty) {
      setState(() => _error = 'Digite sua senha.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await ref.read(accountRepositoryProvider).confirmPassword(_password.text);
      if (mounted) Navigator.of(context).pop(true);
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
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ContentWidth(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Confirme sua senha para continuar',
              style: AppText.listTitle,
            ),
            const SizedBox(height: 6),
            Text(
              'Esta é uma ação sensível. A confirmação vale por 10 minutos.',
              style: context.mutedText,
            ),
            const SizedBox(height: 16),
            PillField(
              label: 'Sua senha:',
              controller: _password,
              password: true,
              autofocus: true,
              errorText: _error,
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 20),
            PillButton(
              label: 'Confirmar',
              loading: _loading,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
