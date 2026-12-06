import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/password_requirements.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../auth/domain/user.dart';
import '../../auth/presentation/session.dart';
import '../data/account_repository.dart';

/// "Senha atual / Nova senha / Repita a nova senha" com os requisitos
/// (8 caracteres para cidadãos, 12 para administradores).
class PasswordChangeForm extends ConsumerStatefulWidget {
  const PasswordChangeForm({super.key, required this.onChanged});

  final void Function(String message, AppUser? user) onChanged;

  @override
  ConsumerState<PasswordChangeForm> createState() => _PasswordChangeFormState();
}

class _PasswordChangeFormState extends ConsumerState<PasswordChangeForm> {
  final _current = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _loading = false;
  Map<String, String?> _errors = {};
  String? _general;

  @override
  void dispose() {
    _current.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  int get _min => (ref.read(sessionProvider).user?.isAdmin ?? false) ? 12 : 8;

  Future<void> _submit() async {
    final errors = <String, String?>{};
    if (_current.text.isEmpty) {
      errors['current_password'] = 'Digite sua senha atual.';
    }
    if (!PasswordPolicy.valid(_password.text, _min)) {
      errors['password'] =
          'A senha precisa ter $_min caracteres ou mais, com letras e números.';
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
      final result = await ref
          .read(accountRepositoryProvider)
          .changePassword(
            current: _current.text,
            password: _password.text,
            confirmation: _confirm.text,
          );
      if (!mounted) return;
      _current.clear();
      _password.clear();
      _confirm.clear();
      widget.onChanged(result.message, result.user);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errors = {
          'current_password': e.fieldError('current_password'),
          'password': e.fieldError('password'),
        };
        _general = e.fieldErrors.isEmpty ? e.userMessage : null;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final min = (ref.watch(sessionProvider).user?.isAdmin ?? false) ? 12 : 8;
    return AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PillField(
            label: 'Senha atual:',
            controller: _current,
            password: true,
            autofillHints: const [AutofillHints.password],
            errorText: _errors['current_password'],
          ),
          const SizedBox(height: 12),
          PillField(
            label: 'Nova senha:',
            controller: _password,
            password: true,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _errors['password'],
            helper: PasswordRequirements(controller: _password, minLength: min),
          ),
          const SizedBox(height: 12),
          PillField(
            label: 'Repita a nova senha:',
            controller: _confirm,
            password: true,
            autofillHints: const [AutofillHints.newPassword],
            errorText: _errors['password_confirmation'],
            onSubmitted: (_) => _submit(),
          ),
          if (_general != null) ...[
            const SizedBox(height: 10),
            Text(_general!, style: context.errorText.copyWith(fontSize: 15)),
          ],
          const SizedBox(height: 24),
          Center(
            child: PillButton(
              label: 'Salvar senha',
              loading: _loading,
              onPressed: _submit,
            ),
          ),
        ],
      ),
    );
  }
}
