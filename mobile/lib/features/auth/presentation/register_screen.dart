import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/password_requirements.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../data/auth_repository.dart';
import 'session.dart';

/// Cadastro ("Crie sua conta:"), seção 7.2 do design.
class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _cpf = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _terms = false;
  bool _privacy = false;
  bool _news = false;
  bool _loading = false;
  Map<String, String?> _errors = {};
  String? _general;

  @override
  void dispose() {
    for (final c in [_name, _email, _cpf, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, String?> _validateLocally() {
    final errors = <String, String?>{};
    if (_name.text.trim().length < 2) errors['name'] = 'Digite seu nome.';
    if (!_email.text.contains('@')) {
      errors['email'] = 'Digite um e-mail válido.';
    }
    if (_cpf.text.isNotEmpty && !isValidCpf(_cpf.text)) {
      errors['cpf'] = 'CPF inválido. Confira os números.';
    }
    if (!PasswordPolicy.valid(_password.text, 8)) {
      errors['password'] =
          'A senha precisa ter 8 caracteres ou mais, com letras e números.';
    }
    if (_confirm.text != _password.text) {
      errors['password_confirmation'] = 'As senhas não são iguais.';
    }
    if (!_terms) {
      errors['accept_terms'] = 'Para criar a conta, aceite os Termos de uso.';
    }
    if (!_privacy) {
      errors['accept_privacy'] =
          'Para criar a conta, aceite a Política de privacidade.';
    }
    return errors;
  }

  Future<void> _submit() async {
    if (_loading) return;
    final local = _validateLocally();
    setState(() {
      _errors = local;
      _general = null;
    });
    if (local.isNotEmpty) return;
    setState(() => _loading = true);
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .register(
            name: _name.text,
            email: _email.text,
            cpf: _cpf.text,
            password: _password.text,
            passwordConfirmation: _confirm.text,
            acceptTerms: _terms,
            acceptPrivacy: _privacy,
            communications: _news,
          );
      if (!mounted) return;
      await ref
          .read(sessionProvider.notifier)
          .signIn(result.token!, result.user!, justRegistered: true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errors = {
          for (final f in [
            'name',
            'email',
            'cpf',
            'password',
            'accept_terms',
            'accept_privacy',
          ])
            f: e.fieldError(f),
        };
        _general = e.fieldErrors.isEmpty ? e.userMessage : null;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _check({
    required bool value,
    required ValueChanged<bool> onChanged,
    required Widget label,
    String? error,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Checkbox(value: value, onChanged: (v) => onChanged(v ?? false)),
            Expanded(child: label),
          ],
        ),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(left: 48),
            child: Text(error, style: context.errorText),
          ),
      ],
    );
  }

  Widget _legalLabel(String prefix, String linkText, String doc) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(prefix, style: AppText.label),
        InkWell(
          onTap: () => context.push(Routes.legalDoc(doc)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
            child: Text(
              linkText,
              style: context.linkText.copyWith(
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return EcoPage(
      title: 'Crie sua conta:',
      leaves: true,
      children: [
        const SizedBox(height: 8),
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PillField(
                label: 'Seu nome:',
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.name],
                errorText: _errors['name'],
              ),
              const SizedBox(height: 12),
              PillField(
                label: 'Seu e-mail:',
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                errorText: _errors['email'],
              ),
              const SizedBox(height: 12),
              PillField(
                label: 'Seu CPF (opcional):',
                controller: _cpf,
                hint: '000.000.000-00',
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                inputFormatters: [CpfInputFormatter()],
                errorText: _errors['cpf'],
              ),
              const SizedBox(height: 12),
              PillField(
                label: 'Crie uma senha:',
                controller: _password,
                password: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                errorText: _errors['password'],
                helper: PasswordRequirements(controller: _password),
              ),
              const SizedBox(height: 12),
              PillField(
                label: 'Repita a senha:',
                controller: _confirm,
                password: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.newPassword],
                errorText: _errors['password_confirmation'],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _check(
          value: _terms,
          onChanged: (v) => setState(() => _terms = v),
          label: _legalLabel(
            'Li e aceito os ',
            'Termos de uso',
            'terms-of-use',
          ),
          error: _errors['accept_terms'],
        ),
        _check(
          value: _privacy,
          onChanged: (v) => setState(() => _privacy = v),
          label: _legalLabel(
            'Li e aceito a ',
            'Política de privacidade',
            'privacy-policy',
          ),
          error: _errors['accept_privacy'],
        ),
        _check(
          value: _news,
          onChanged: (v) => setState(() => _news = v),
          label: const Text(
            'Quero receber novidades do EcoMap',
            style: AppText.label,
          ),
        ),
        if (_general != null) ...[
          const SizedBox(height: 8),
          Text(
            _general!,
            style: context.errorText.copyWith(fontSize: 15),
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 20),
        Center(
          child: PillButton(
            label: 'Criar conta',
            loading: _loading,
            onPressed: _submit,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Text('Já tem uma conta?', style: AppText.label),
            TextButton(
              onPressed: () => context.go(Routes.login),
              child: const Text('Entrar'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Seu CPF fica guardado criptografado e só aparece mascarado.',
          style: context.mutedText,
          textAlign: TextAlign.center,
        ),
      ],
    );
  }
}
