import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/code_input.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../profile/data/account_repository.dart';
import '../data/auth_repository.dart';
import 'session.dart';

/// "Confira seu e-mail" (seção 7.3).
class VerifyEmailScreen extends ConsumerStatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  ConsumerState<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends ConsumerState<VerifyEmailScreen> {
  final _code = TextEditingController();
  Timer? _timer;
  int _wait = 0;
  bool _loading = false;
  bool _resending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Logo após o cadastro (ou troca de e-mail) o código acabou de ser enviado.
    if (ref.read(sessionProvider).justRegistered) _startCountdown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startCountdown([int seconds = 60]) {
    _timer?.cancel();
    setState(() => _wait = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _wait = _wait > 0 ? _wait - 1 : 0);
      if (_wait == 0) t.cancel();
    });
  }

  void _leave() {
    ref.read(sessionProvider.notifier).finishRegistrationFlow();
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.home);
    }
  }

  Future<void> _submit() async {
    if (_loading) return;
    if (_code.text.length != 6) {
      setState(() => _error = 'Digite os 6 números do código.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await ref
          .read(authRepositoryProvider)
          .verifyEmail(_code.text);
      if (!mounted) return;
      ref.read(sessionProvider.notifier).updateUser(user);
      showMessage(context, 'E-mail confirmado.');
      _leave();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.fieldError('code') ?? e.userMessage;
        _code.clear();
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _resend() async {
    if (_resending || _wait > 0) return;
    setState(() => _resending = true);
    try {
      final message = await ref.read(authRepositoryProvider).resendEmail();
      if (!mounted) return;
      showMessage(context, message);
      _startCountdown();
    } on ApiException catch (e) {
      if (!mounted) return;
      showMessage(context, e.userMessage);
      final retry = e.data['retry_after'];
      if (retry is num) _startCountdown(retry.toInt());
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _changeEmail() async {
    final controller = TextEditingController(
      text: ref.read(sessionProvider).user?.email,
    );
    final password = TextEditingController();
    String? error;
    String? passwordError;
    var saving = false;
    final changed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            0,
            20,
            20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Usar outro e-mail', style: AppText.listTitle),
              const SizedBox(height: 12),
              PillField(
                label: 'Seu e-mail:',
                controller: controller,
                keyboardType: TextInputType.emailAddress,
                autofocus: true,
                errorText: error,
              ),
              const SizedBox(height: 12),
              PillField(
                label: 'Sua senha:',
                controller: password,
                password: true,
                autofillHints: const [AutofillHints.password],
                errorText: passwordError,
              ),
              const SizedBox(height: 16),
              PillButton(
                label: 'Enviar código',
                loading: saving,
                onPressed: () async {
                  if (password.text.isEmpty) {
                    setSheet(
                      () => passwordError =
                          'Digite sua senha para trocar o e-mail.',
                    );
                    return;
                  }
                  setSheet(() {
                    saving = true;
                    error = null;
                    passwordError = null;
                  });
                  try {
                    final result = await ref
                        .read(accountRepositoryProvider)
                        .updateProfile({
                          'email': controller.text.trim(),
                          'current_password': password.text,
                        });
                    if (result.user != null) {
                      ref
                          .read(sessionProvider.notifier)
                          .updateUser(result.user!);
                    }
                    if (context.mounted) Navigator.of(context).pop(true);
                  } on ApiException catch (e) {
                    setSheet(() {
                      saving = false;
                      passwordError = e.fieldError('current_password');
                      error =
                          e.fieldError('email') ??
                          (passwordError == null ? e.userMessage : null);
                    });
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
    controller.dispose();
    password.dispose();
    if (changed == true && mounted) {
      showMessage(context, 'Enviamos um código para o novo e-mail.');
      _startCountdown();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).user;
    if (user != null && user.emailVerified) {
      return EcoPage(
        title: 'Confira seu e-mail',
        leaves: true,
        children: [
          const SizedBox(height: 12),
          Text(
            'Seu e-mail ${user.email} já está confirmado.',
            style: AppText.bodyText,
          ),
          const SizedBox(height: 20),
          Center(
            child: PillButton(label: 'Continuar', onPressed: _leave),
          ),
        ],
      );
    }
    return EcoPage(
      title: 'Confira seu e-mail',
      leaves: true,
      onBack: _leave,
      children: [
        const SizedBox(height: 12),
        Text(
          'Enviamos um código de 6 dígitos para ${user?.email ?? 'o seu e-mail'}.',
          style: AppText.bodyText.copyWith(fontSize: 16),
        ),
        const SizedBox(height: 20),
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
        const SizedBox(height: 16),
        Center(
          child: TextButton(
            onPressed: _wait > 0 || _resending ? null : _resend,
            child: Text(_wait > 0 ? 'Reenviar em $_wait s' : 'Reenviar código'),
          ),
        ),
        Center(
          child: TextButton(
            onPressed: _changeEmail,
            child: const Text('Usar outro e-mail'),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Sem confirmar o e-mail você já pode consultar o mapa. Para sugerir pontos, a confirmação é necessária.',
          style: context.mutedText,
          textAlign: TextAlign.center,
        ),
        Center(
          child: TextButton(onPressed: _leave, child: const Text('Agora não')),
        ),
      ],
    );
  }
}
