import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import 'package:qr_flutter/qr_flutter.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/code_input.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../auth/presentation/session.dart';
import '../data/account_repository.dart';
import 'password_confirm.dart';

/// Verificação em duas etapas (seção 7.6). Opcional para cidadãos,
/// obrigatória para administradores.
class TwoFactorSetupScreen extends ConsumerStatefulWidget {
  const TwoFactorSetupScreen({super.key, this.adminRequired = false});

  /// Chegou aqui pelo primeiro acesso administrativo.
  final bool adminRequired;

  @override
  ConsumerState<TwoFactorSetupScreen> createState() =>
      _TwoFactorSetupScreenState();
}

class _TwoFactorSetupScreenState extends ConsumerState<TwoFactorSetupScreen> {
  TwoFactorSetup? _setup;
  List<String>? _recoveryCodes;
  final _code = TextEditingController();
  bool _loading = false;
  bool _saved = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final setup = await ref.read(accountRepositoryProvider).startTwoFactor();
      if (mounted) setState(() => _setup = setup);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirm() async {
    if (_code.text.length != 6) {
      setState(() => _error = 'Digite os 6 números do código.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final codes = await ref
          .read(accountRepositoryProvider)
          .confirmTwoFactor(_code.text);
      if (!mounted) return;
      setState(() {
        _recoveryCodes = codes;
        _setup = null;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.fieldError('code') ?? e.userMessage;
          _code.clear();
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _finish() async {
    await ref.read(sessionProvider.notifier).refreshUser();
    if (!mounted) return;
    setState(() => _recoveryCodes = null);
    if (widget.adminRequired) {
      context.go(Routes.admin);
    }
  }

  Future<void> _disable() async {
    final controller = TextEditingController();
    final password = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Desativar a verificação em duas etapas'),
        content: PillField(
          label: 'Digite sua senha para confirmar:',
          controller: controller,
          password: true,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            style: TextButton.styleFrom(foregroundColor: context.eco.ink),
            child: const Text('Cancelar'),
          ),
          PillButton(
            label: 'Desativar',
            compact: true,
            variant: PillVariant.danger,
            onPressed: () => Navigator.of(context).pop(controller.text),
          ),
        ],
      ),
    );
    controller.dispose();
    if (password == null || password.isEmpty) return;
    try {
      await ref.read(accountRepositoryProvider).disableTwoFactor(password);
      await ref.read(sessionProvider.notifier).refreshUser();
      if (mounted) {
        showMessage(context, 'Verificação em duas etapas desativada.');
      }
    } on ApiException catch (e) {
      if (mounted) {
        showMessage(context, e.fieldError('password') ?? e.userMessage);
      }
    }
  }

  Future<void> _regenerate() async {
    final ok = await confirmAction(
      context,
      title: 'Gerar novos códigos',
      message: 'Os códigos de recuperação anteriores deixam de valer.',
      confirmLabel: 'Gerar',
    );
    if (!ok || !mounted) return;
    final codes = await runSensitive(
      context,
      ref,
      () => ref.read(accountRepositoryProvider).regenerateRecoveryCodes(),
    );
    if (codes != null && mounted) setState(() => _recoveryCodes = codes);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).user;
    final enabled = user?.twoFactorEnabled ?? false;
    final admin = user?.isAdmin ?? false;

    final codes = _recoveryCodes;
    if (codes != null) return _codesView(codes);

    return EcoPage(
      title: 'Verificação em duas etapas',
      titleStyle: AppText.sectionTitle,
      showBack: !widget.adminRequired || enabled,
      children: [
        if (widget.adminRequired && !enabled) ...[
          const NoticeBox(
            icon: PhosphorIconsRegular.shieldWarning,
            text: 'Para abrir a área administrativa, configure a verificação em duas etapas.',
          ),
          const SizedBox(height: 16),
        ],
        if (enabled && _setup == null) ...[
          Row(
            children: [
              Icon(
                PhosphorIconsBold.checkCircle,
                color: context.eco.primary,
                size: 28,
              ),
              const SizedBox(width: 10),
              Text(
                'Ativada',
                style: AppText.listTitle.copyWith(color: context.eco.primary),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            admin
                ? 'Para administradores, a verificação em duas etapas é obrigatória.'
                : 'Ao entrar, pedimos o código do seu aplicativo autenticador.',
            style: AppText.bodyText,
          ),
          const SizedBox(height: 20),
          Center(
            child: PillButton(
              label: 'Gerar novos códigos de recuperação',
              uppercase: false,
              compact: true,
              variant: PillVariant.outline,
              onPressed: _regenerate,
            ),
          ),
          if (!admin) ...[
            const SizedBox(height: 12),
            Center(
              child: TextButton(
                onPressed: _disable,
                style: TextButton.styleFrom(
                  foregroundColor: context.eco.danger,
                ),
                child: const Text('Desativar'),
              ),
            ),
          ],
        ] else if (_setup == null) ...[
          const Text(
            'Além da senha, você confirma a entrada com um código do seu celular. Mesmo que alguém descubra sua senha, não consegue entrar.',
            style: AppText.bodyText,
          ),
          const SizedBox(height: 16),
          if (!admin)
            SwitchListTile(
              value: false,
              onChanged: _loading ? null : (_) => _start(),
              title: const Text('Ativar', style: AppText.label),
              contentPadding: EdgeInsets.zero,
            )
          else
            Center(
              child: PillButton(
                label: 'Configurar agora',
                loading: _loading,
                onPressed: _start,
              ),
            ),
        ] else
          ..._setupSteps(_setup!),
      ],
    );
  }

  List<Widget> _setupSteps(TwoFactorSetup setup) {
    return [
      const _Step(
        number: 1,
        title: 'Instale um aplicativo autenticador',
        text: 'Por exemplo: Google Authenticator, Microsoft Authenticator ou Aegis.',
      ),
      _Step(
        number: 2,
        title: 'Adicione o EcoMap no aplicativo',
        text: 'Copie a chave e cole no aplicativo, ou leia o QR code com outro aparelho.',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 8),
            SelectableText(
              setup.secret,
              style: AppText.label.copyWith(
                fontFamily: 'monospace',
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(height: 8),
            PillButton(
              label: 'Copiar chave',
              uppercase: false,
              compact: true,
              variant: PillVariant.outline,
              icon: PhosphorIconsRegular.copy,
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: setup.secret));
                if (mounted) showMessage(context, 'Chave copiada.');
              },
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              // Fundo branco sempre: leitores de QR precisam de contraste.
              decoration: BoxDecoration(
                color: const Color(0xFFFFFFFF),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: context.eco.line),
              ),
              child: QrImageView(
                data: setup.otpauthUrl,
                size: 180,
                backgroundColor: const Color(0xFFFFFFFF),
                semanticsLabel: 'QR code para configurar o autenticador',
              ),
            ),
          ],
        ),
      ),
      _Step(
        number: 3,
        title: 'Digite o primeiro código',
        text: 'O código de 6 dígitos que aparece no aplicativo.',
        child: Padding(
          padding: const EdgeInsets.only(top: 10),
          child: CodeInput(
            controller: _code,
            autofocus: false,
            errorText: _error,
            onCompleted: (_) => _confirm(),
          ),
        ),
      ),
      const SizedBox(height: 16),
      Center(
        child: PillButton(
          label: 'Ativar',
          loading: _loading,
          onPressed: _confirm,
        ),
      ),
    ];
  }

  Widget _codesView(List<String> codes) {
    return EcoPage(
      title: 'Códigos de recuperação',
      titleStyle: AppText.sectionTitle,
      showBack: false,
      children: [
        const NoticeBox(
          icon: PhosphorIconsRegular.key,
          text: 'Guarde estes códigos em lugar seguro. Eles só aparecem agora. Cada um permite entrar uma vez se você perder o celular.',
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: context.eco.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.eco.line),
          ),
          child: Wrap(
            spacing: 24,
            runSpacing: 8,
            children: [
              for (final c in codes)
                SelectableText(
                  c,
                  style: AppText.label.copyWith(fontFamily: 'monospace'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Center(
          child: PillButton(
            label: 'Copiar códigos',
            uppercase: false,
            compact: true,
            variant: PillVariant.outline,
            icon: PhosphorIconsRegular.copy,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: codes.join('\n')));
              if (mounted) showMessage(context, 'Códigos copiados.');
            },
          ),
        ),
        const SizedBox(height: 12),
        CheckboxListTile(
          value: _saved,
          onChanged: (v) => setState(() => _saved = v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          title: const Text('Guardei meus códigos', style: AppText.label),
        ),
        const SizedBox(height: 12),
        Center(
          child: PillButton(
            label: 'Continuar',
            onPressed: _saved ? _finish : null,
          ),
        ),
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.text,
    this.child,
  });

  final int number;
  final String title;
  final String text;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: context.eco.primary,
              shape: BoxShape.circle,
            ),
            child: Text(
              '$number',
              style: AppText.buttonSmall.copyWith(color: context.eco.onPrimary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppText.listTitle),
                const SizedBox(height: 2),
                Text(text, style: AppText.bodyText),
                ?child,
              ],
            ),
          ),
        ],
      ),
    );
  }
}
