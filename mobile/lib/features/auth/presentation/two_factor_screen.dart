import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/code_input.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../data/auth_repository.dart';
import 'session.dart';

/// "Código de verificação" depois da senha (administradores e quem ativou 2FA).
class TwoFactorScreen extends ConsumerStatefulWidget {
  const TwoFactorScreen({super.key, required this.challenge});

  final String? challenge;

  @override
  ConsumerState<TwoFactorScreen> createState() => _TwoFactorScreenState();
}

class _TwoFactorScreenState extends ConsumerState<TwoFactorScreen> {
  final _code = TextEditingController();
  final _recovery = TextEditingController();
  bool _useRecovery = false;
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    _recovery.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final challenge = widget.challenge;
    if (challenge == null || _loading) return;
    if (!_useRecovery && _code.text.length != 6) {
      setState(() => _error = 'Digite os 6 números do código.');
      return;
    }
    if (_useRecovery && _recovery.text.trim().isEmpty) {
      setState(() => _error = 'Digite um código de recuperação.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .twoFactorChallenge(
            challenge,
            code: _useRecovery ? null : _code.text,
            recoveryCode: _useRecovery ? _recovery.text : null,
          );
      if (!mounted) return;
      await ref
          .read(sessionProvider.notifier)
          .signIn(result.token!, result.user!);
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'challenge_expired') {
        ref
            .read(sessionProvider.notifier)
            .signOut(callApi: false, message: e.userMessage);
        context.go(Routes.login);
        return;
      }
      setState(() {
        _error =
            e.fieldError('code') ??
            e.fieldError('recovery_code') ??
            e.userMessage;
        _code.clear();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.challenge == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) context.go(Routes.login);
      });
      return const SizedBox.shrink();
    }
    return EcoPage(
      title: 'Código de verificação',
      leaves: true,
      children: [
        const SizedBox(height: 12),
        Text(
          _useRecovery
              ? 'Digite um dos seus códigos de recuperação. Cada código vale uma vez.'
              : 'Digite o código de 6 dígitos do seu aplicativo autenticador.',
          style: AppText.bodyText.copyWith(fontSize: 16),
        ),
        const SizedBox(height: 20),
        if (_useRecovery)
          PillField(
            label: 'Código de recuperação:',
            controller: _recovery,
            autofocus: true,
            errorText: _error,
            onSubmitted: (_) => _submit(),
          )
        else
          CodeInput(
            controller: _code,
            errorText: _error,
            onCompleted: (_) => _submit(),
          ),
        const SizedBox(height: 24),
        Center(
          child: PillButton(
            label: 'Confirmar',
            loading: _loading,
            onPressed: _submit,
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: TextButton(
            onPressed: () => setState(() {
              _useRecovery = !_useRecovery;
              _error = null;
            }),
            child: Text(
              _useRecovery
                  ? 'Usar o código do aplicativo'
                  : 'Usar um código de recuperação',
            ),
          ),
        ),
      ],
    );
  }
}
