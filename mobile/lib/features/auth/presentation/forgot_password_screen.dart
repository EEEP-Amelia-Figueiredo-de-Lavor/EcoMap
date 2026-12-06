import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/code_input.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/password_requirements.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../data/auth_repository.dart';
import 'session.dart';

/// Redefinir senha, tudo no app (seção 7.4): identificação → código → nova senha.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _identifier = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  int _step = 1;
  bool _loading = false;
  String? _sentMessage;
  Map<String, String?> _errors = {};
  String? _general;

  @override
  void dispose() {
    for (final c in [_identifier, _code, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_identifier.text.trim().isEmpty) {
      setState(() => _errors = {'identifier': 'Digite seu e-mail ou CPF.'});
      return;
    }
    setState(() {
      _loading = true;
      _errors = {};
      _general = null;
    });
    try {
      final message = await ref
          .read(authRepositoryProvider)
          .forgotPassword(_identifier.text);
      if (!mounted) return;
      setState(() {
        _sentMessage = message;
        _step = 2;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _errors = {'identifier': e.fieldError('identifier')};
          _general = e.fieldErrors.isEmpty ? e.userMessage : null;
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _toPassword() {
    if (_code.text.length != 6) {
      setState(() => _errors = {'code': 'Digite os 6 números do código.'});
      return;
    }
    setState(() {
      _errors = {};
      _step = 3;
    });
  }

  Future<void> _save() async {
    final errors = <String, String?>{};
    if (!PasswordPolicy.valid(_password.text, 8)) {
      errors['password'] =
          'A senha precisa ter 8 caracteres ou mais, com letras e números.';
    }
    if (_confirm.text != _password.text) {
      errors['password_confirmation'] = 'As senhas não são iguais.';
    }
    setState(() {
      _errors = errors;
      _general = null;
    });
    if (errors.isNotEmpty) return;
    setState(() => _loading = true);
    try {
      final message = await ref
          .read(authRepositoryProvider)
          .resetPassword(
            identifier: _identifier.text,
            code: _code.text,
            password: _password.text,
            confirmation: _confirm.text,
          );
      if (!mounted) return;
      await ref
          .read(sessionProvider.notifier)
          .signOut(callApi: false, message: message);
      if (mounted) context.go(Routes.login);
    } on ApiException catch (e) {
      if (!mounted) return;
      final codeError =
          e.fieldError('code') ??
          (e.code != null && e.code!.startsWith('code_')
              ? e.userMessage
              : null);
      setState(() {
        if (codeError != null) {
          _step = 2;
          _code.clear();
          _errors = {'code': codeError};
        } else {
          _errors = {'password': e.fieldError('password')};
          _general = e.fieldErrors.isEmpty ? e.userMessage : null;
        }
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return EcoPage(
      title: 'Redefinir senha',
      leaves: true,
      onBack: _step == 1
          ? null
          : () => setState(() {
              _step -= 1;
              _errors = {};
            }),
      children: [
        Text('Passo $_step de 3', style: context.mutedText),
        const SizedBox(height: 12),
        ...switch (_step) {
          1 => [
            PillField(
              label: 'Seu e-mail ou CPF:',
              controller: _identifier,
              keyboardType: TextInputType.emailAddress,
              autofocus: true,
              errorText: _errors['identifier'],
              onSubmitted: (_) => _sendCode(),
            ),
            const SizedBox(height: 24),
            Center(
              child: PillButton(
                label: 'Enviar código',
                loading: _loading,
                onPressed: _sendCode,
              ),
            ),
          ],
          2 => [
            if (_sentMessage != null) ...[
              NoticeBox(
                icon: PhosphorIconsRegular.envelopeSimple,
                text: _sentMessage!,
              ),
              const SizedBox(height: 20),
            ],
            const Text('Digite o código:', style: AppText.label),
            const SizedBox(height: 8),
            CodeInput(
              controller: _code,
              errorText: _errors['code'],
              onCompleted: (_) => _toPassword(),
            ),
            const SizedBox(height: 24),
            Center(
              child: PillButton(label: 'Continuar', onPressed: _toPassword),
            ),
            Center(
              child: TextButton(
                onPressed: _loading ? null : _sendCode,
                child: const Text('Reenviar código'),
              ),
            ),
          ],
          _ => [
            PillField(
              label: 'Crie uma nova senha:',
              controller: _password,
              password: true,
              autofocus: true,
              errorText: _errors['password'],
              helper: PasswordRequirements(controller: _password),
            ),
            const SizedBox(height: 12),
            PillField(
              label: 'Repita a senha:',
              controller: _confirm,
              password: true,
              errorText: _errors['password_confirmation'],
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: 8),
            Text(
              'Administradores precisam de uma senha com 12 caracteres ou mais.',
              style: context.mutedText,
            ),
            const SizedBox(height: 24),
            Center(
              child: PillButton(
                label: 'Salvar senha',
                loading: _loading,
                onPressed: _save,
              ),
            ),
          ],
        },
        if (_general != null) ...[
          const SizedBox(height: 12),
          Text(
            _general!,
            style: context.errorText.copyWith(fontSize: 15),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }
}
