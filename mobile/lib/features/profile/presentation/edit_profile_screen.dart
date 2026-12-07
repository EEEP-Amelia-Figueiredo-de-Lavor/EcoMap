import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../auth/presentation/session.dart';
import '../data/account_repository.dart';

/// "Editar meus dados": nome, e-mail, telefone e CPF.
class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  late final _user = ref.read(sessionProvider).user!;
  late final _name = TextEditingController(text: _user.name);
  late final _email = TextEditingController(text: _user.email);
  late final _phone = TextEditingController(text: _user.phone ?? '');
  final _cpf = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  Map<String, String?> _errors = {};

  @override
  void dispose() {
    for (final c in [_name, _email, _phone, _cpf, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _emailChanged => _email.text.trim().toLowerCase() != _user.email;

  @override
  void initState() {
    super.initState();
    // Mostra ou esconde o campo de senha conforme o e-mail muda.
    _email.addListener(() => setState(() {}));
  }

  Future<void> _save() async {
    final data = <String, dynamic>{};
    if (_name.text.trim() != _user.name) data['name'] = _name.text.trim();
    if (_emailChanged) {
      if (_password.text.isEmpty) {
        setState(
          () => _errors = {
            'current_password': 'Digite sua senha atual para trocar o e-mail.',
          },
        );
        return;
      }
      data['email'] = _email.text.trim();
      data['current_password'] = _password.text;
    }
    if (_phone.text.trim() != (_user.phone ?? '')) {
      data['phone'] = _phone.text.trim().isEmpty ? null : _phone.text.trim();
    }
    if (_cpf.text.trim().isNotEmpty) {
      if (!isValidCpf(_cpf.text)) {
        setState(() => _errors = {'cpf': 'CPF inválido. Confira os números.'});
        return;
      }
      data['cpf'] = _cpf.text.trim();
    }
    if (data.isEmpty) {
      showMessage(context, 'Nada foi alterado.');
      return;
    }
    setState(() {
      _loading = true;
      _errors = {};
    });
    try {
      final result = await ref
          .read(accountRepositoryProvider)
          .updateProfile(data);
      if (!mounted) return;
      if (result.user != null) {
        ref.read(sessionProvider.notifier).updateUser(result.user!);
      }
      showMessage(context, result.message);
      if (data.containsKey('email')) {
        context.pushReplacement(Routes.verifyEmail);
      } else {
        context.pop();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errors = {
          for (final f in ['name', 'email', 'phone', 'cpf', 'current_password'])
            f: e.fieldError(f),
        };
      });
      if (e.fieldErrors.isEmpty) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return EcoPage(
      title: 'Meus dados',
      children: [
        PillField(
          label: 'Seu nome:',
          controller: _name,
          textCapitalization: TextCapitalization.words,
          errorText: _errors['name'],
        ),
        const SizedBox(height: 12),
        PillField(
          label: 'Seu e-mail:',
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          errorText: _errors['email'],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4, left: 8),
          child: Text(
            'Se trocar o e-mail, enviaremos um código para confirmar o novo endereço e um aviso para o antigo.',
            style: context.mutedText,
          ),
        ),
        if (_emailChanged) ...[
          const SizedBox(height: 12),
          PillField(
            label: 'Sua senha atual (para trocar o e-mail):',
            controller: _password,
            password: true,
            autofillHints: const [AutofillHints.password],
            errorText: _errors['current_password'],
          ),
        ],
        const SizedBox(height: 12),
        PillField(
          label: 'Seu telefone (opcional):',
          controller: _phone,
          keyboardType: TextInputType.phone,
          inputFormatters: [PhoneInputFormatter()],
          errorText: _errors['phone'],
        ),
        const SizedBox(height: 12),
        PillField(
          label: _user.cpfMasked == null
              ? 'Seu CPF (opcional):'
              : 'Trocar CPF (atual: ${_user.cpfMasked}):',
          controller: _cpf,
          hint: '000.000.000-00',
          keyboardType: TextInputType.number,
          inputFormatters: [CpfInputFormatter()],
          errorText: _errors['cpf'],
        ),
        const SizedBox(height: 28),
        Center(
          child: PillButton(
            label: 'Salvar',
            loading: _loading,
            onPressed: _save,
          ),
        ),
      ],
    );
  }
}
