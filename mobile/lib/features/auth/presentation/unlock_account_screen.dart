import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/eco_icons.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/code_input.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../data/auth_repository.dart';

/// Desbloquear a conta antes do tempo: código no e-mail → conta liberada,
/// com a lista dos aparelhos que erraram a senha.
class UnlockAccountScreen extends ConsumerStatefulWidget {
  const UnlockAccountScreen({super.key, this.identifier});

  /// E-mail ou CPF digitado no login (opcional).
  final String? identifier;

  @override
  ConsumerState<UnlockAccountScreen> createState() =>
      _UnlockAccountScreenState();
}

class _UnlockAccountScreenState extends ConsumerState<UnlockAccountScreen> {
  late final _identifier = TextEditingController(text: widget.identifier);
  final _code = TextEditingController();
  int _step = 1;
  bool _loading = false;
  String? _sentMessage;
  Map<String, String?> _errors = {};
  String? _general;
  UnlockResult? _result;

  @override
  void dispose() {
    _identifier.dispose();
    _code.dispose();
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
          .requestUnlock(_identifier.text);
      if (!mounted) return;
      setState(() {
        _sentMessage = message;
        _step = 2;
        _code.clear();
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

  Future<void> _unlock() async {
    if (_code.text.length != 6) {
      setState(() => _errors = {'code': 'Digite os 6 números do código.'});
      return;
    }
    setState(() {
      _loading = true;
      _errors = {};
      _general = null;
    });
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .unlock(_identifier.text, _code.text);
      if (!mounted) return;
      setState(() {
        _result = result;
        _step = 3;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _code.clear();
        _errors = {'code': e.fieldError('code') ?? e.userMessage};
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return EcoPage(
      title: 'Desbloquear conta',
      leaves: true,
      onBack: _step == 2
          ? () => setState(() {
              _step = 1;
              _errors = {};
            })
          : null,
      children: [
        ...switch (_step) {
          1 => [
            const Text(
              'Sua conta foi bloqueada por alguns minutos depois de várias '
              'tentativas com a senha errada. Você pode esperar ou receber um '
              'código no e-mail cadastrado para desbloquear agora.',
              style: AppText.reading,
            ),
            const SizedBox(height: 20),
            PillField(
              label: 'Seu e-mail ou CPF:',
              controller: _identifier,
              keyboardType: TextInputType.emailAddress,
              autofocus: widget.identifier == null,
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
              onCompleted: (_) => _unlock(),
            ),
            const SizedBox(height: 24),
            Center(
              child: PillButton(
                label: 'Desbloquear',
                loading: _loading,
                onPressed: _unlock,
              ),
            ),
            Center(
              child: TextButton(
                onPressed: _loading ? null : _sendCode,
                child: const Text('Reenviar código'),
              ),
            ),
          ],
          _ => [_ResultView(result: _result!)],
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

class _ResultView extends StatelessWidget {
  const _ResultView({required this.result});

  final UnlockResult result;

  @override
  Widget build(BuildContext context) {
    final attempts = result.attempts;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NoticeBox(
          icon: PhosphorIconsRegular.shieldCheck,
          text: result.message,
          color: context.eco.primary,
        ),
        const SizedBox(height: 24),
        if (attempts.isEmpty)
          Text(
            'Não há registro de aparelhos para mostrar.',
            style: context.mutedText,
          )
        else ...[
          const Text('Tentativas com a senha errada:', style: AppText.label),
          const SizedBox(height: 8),
          for (final a in attempts) _AttemptTile(attempt: a),
          const SizedBox(height: 16),
          const NoticeBox(
            icon: PhosphorIconsRegular.warning,
            text:
                'Não reconhece algum desses aparelhos? Alguém pode estar '
                'tentando adivinhar sua senha. Troque sua senha assim que entrar.',
          ),
        ],
        const SizedBox(height: 24),
        Center(
          child: PillButton(
            label: 'Entrar',
            onPressed: () => context.go(Routes.login),
          ),
        ),
        Center(
          child: TextButton(
            onPressed: () => context.go(Routes.forgotPassword),
            child: const Text('Prefiro criar uma nova senha'),
          ),
        ),
      ],
    );
  }
}

class _AttemptTile extends StatelessWidget {
  const _AttemptTile({required this.attempt});

  final FailedAttempt attempt;

  @override
  Widget build(BuildContext context) {
    final at = attempt.at;
    final when = at == null
        ? 'Data desconhecida'
        : '${_two(at.day)}/${_two(at.month)}/${at.year} às '
              '${_two(at.hour)}:${_two(at.minute)}';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const Icon(PhosphorIconsRegular.deviceMobile),
        title: Text(attempt.device),
        subtitle: Text('$when · IP ${attempt.ip}'),
      ),
    );
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}
