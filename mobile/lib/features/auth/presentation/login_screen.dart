import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../data/auth_repository.dart';
import 'session.dart';

/// Tela 01 do design: "Faça seu login:".
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _identifier = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  ApiException? _error;

  @override
  void dispose() {
    _identifier.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_loading) return;
    final identifier = _identifier.text.trim();
    if (identifier.isEmpty || _password.text.isEmpty) {
      setState(
        () => _error = ApiException(
          statusCode: 422,
          userMessage: 'Digite seu e-mail ou CPF e sua senha.',
        ),
      );
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    ref.read(sessionProvider.notifier).clearFlash();
    try {
      final result = await ref
          .read(authRepositoryProvider)
          .login(identifier, _password.text);
      if (!mounted) return;
      if (result.twoFactorRequired) {
        context.push(Routes.twoFactor, extra: result.challenge);
      } else {
        await ref
            .read(sessionProvider.notifier)
            .signIn(result.token!, result.user!);
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final flash = ref.watch(sessionProvider.select((s) => s.flash));
    final error = _error;
    return Scaffold(
      body: LeavesBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const _BrandBar(),
                      ContentWidth(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
                          child: AutofillGroup(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Semantics(
                                  header: true,
                                  child: const Text(
                                    'Faça seu login:',
                                    style: AppText.loginTitle,
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                const SizedBox(height: 28),
                                if (flash != null) ...[
                                  NoticeBox(
                                    icon: PhosphorIconsRegular.info,
                                    text: flash,
                                  ),
                                  const SizedBox(height: 16),
                                ],
                                PillField(
                                  label: 'Digite seu E-mail ou CPF:',
                                  controller: _identifier,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  autofillHints: const [
                                    AutofillHints.email,
                                    AutofillHints.username,
                                  ],
                                  errorText: error?.fieldError('identifier'),
                                ),
                                const SizedBox(height: 12),
                                PillField(
                                  label: 'Digite sua senha:',
                                  controller: _password,
                                  password: true,
                                  textInputAction: TextInputAction.done,
                                  autofillHints: const [AutofillHints.password],
                                  onSubmitted: (_) => _submit(),
                                  errorText: error?.fieldError('password'),
                                ),
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Wrap(
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      const Padding(
                                        padding: EdgeInsets.only(left: 10),
                                        child: Text(
                                          'Esqueceu sua senha?',
                                          style: AppText.label,
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            context.push(Routes.forgotPassword),
                                        child: const Text('Redefinir senha'),
                                      ),
                                    ],
                                  ),
                                ),
                                if (error != null &&
                                    error.fieldErrors.isEmpty) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    error.userMessage,
                                    style: context.errorText.copyWith(
                                      fontSize: 15,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  if (error.code == 'account_locked')
                                    Center(
                                      child: TextButton.icon(
                                        icon: const Icon(
                                          PhosphorIconsRegular.envelopeSimple,
                                        ),
                                        label: const Text(
                                          'Desbloquear agora pelo e-mail',
                                        ),
                                        onPressed: () => context.push(
                                          Routes.unlockAccount,
                                          extra: _identifier.text.trim(),
                                        ),
                                      ),
                                    ),
                                ],
                                const SizedBox(height: 20),
                                Center(
                                  child: PillButton(
                                    label: 'Entrar',
                                    loading: _loading,
                                    onPressed: _submit,
                                  ),
                                ),
                                const SizedBox(height: 48),
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 12,
                                  runSpacing: 8,
                                  children: [
                                    const Text(
                                      'Não possui uma conta?',
                                      style: AppText.label,
                                    ),
                                    PillButton(
                                      label: 'Crie sua conta',
                                      compact: true,
                                      onPressed: () =>
                                          context.push(Routes.register),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      const _CreditsBar(),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cabeçalho do login: logo + "EcoMap" sobre o fundo de folhas.
class _BrandBar extends StatelessWidget {
  const _BrandBar();

  @override
  Widget build(BuildContext context) {
    // Sem faixa de fundo: logo e nome ficam direto sobre as folhas.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: ContentWidth(
        child: Row(
          children: [
            const EcoLogo(size: 56),
            Expanded(
              child: Text(
                'EcoMap',
                textAlign: TextAlign.center,
                style: AppText.button.copyWith(
                  color: context.eco.primary,
                  fontSize: 24,
                ),
              ),
            ),
            const SizedBox(width: 56),
          ],
        ),
      ),
    );
  }
}

class _CreditsBar extends StatelessWidget {
  const _CreditsBar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      child: Text(
        '© Pensado, desenhado e desenvolvido por 3º informática 2026',
        textAlign: TextAlign.center,
        style: AppText.small.copyWith(color: context.eco.muted),
      ),
    );
  }
}
