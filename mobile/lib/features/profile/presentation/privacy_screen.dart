import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/session.dart';
import '../data/account_repository.dart';

/// "Privacidade e dados" (seção 7.7).
class PrivacyScreen extends ConsumerStatefulWidget {
  const PrivacyScreen({super.key});

  @override
  ConsumerState<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends ConsumerState<PrivacyScreen> {
  bool _saving = false;

  Future<void> _toggle(Consent consent, bool granted) async {
    setState(() => _saving = true);
    try {
      await ref
          .read(accountRepositoryProvider)
          .setConsent(consent.type, granted);
      ref.invalidate(consentsProvider);
      if (mounted) {
        showMessage(
          context,
          granted ? 'Consentimento registrado.' : 'Consentimento revogado.',
        );
      }
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  static String? _docFor(String type) => switch (type) {
    'terms_of_use' => 'terms-of-use',
    'privacy_policy' => 'privacy-policy',
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).user;
    final consents = ref.watch(consentsProvider);
    if (user == null) return const SizedBox.shrink();
    return EcoPage(
      title: 'Privacidade e dados',
      titleStyle: AppText.sectionTitle,
      children: [
        const SectionTitle('O que o EcoMap guarda sobre você', top: 4),
        _Data('Nome', user.name),
        _Data('E-mail', user.email),
        _Data('CPF', user.cpfMasked ?? 'Não informado'),
        _Data('Telefone', user.phone ?? 'Não informado'),
        _Data('Data de cadastro', Dates.date(user.createdAt)),
        _Data('Sugestões enviadas', '${user.suggestionsCount}'),
        const SizedBox(height: 12),
        const NoticeBox(
          icon: PhosphorIconsRegular.mapPinSimpleArea,
          text: 'Sua localização é usada só para mostrar os pontos perto de você e não fica guardada.',
        ),
        const SectionTitle('Consentimentos'),
        consents.when(
          loading: () => const LoadingMessage(),
          error: (e, _) => ErrorMessage(
            error: e,
            onRetry: () => ref.invalidate(consentsProvider),
          ),
          data: (list) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final c in list)
                if (c.optional)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: c.granted,
                    onChanged: _saving ? null : (v) => _toggle(c, v),
                    title: Text(
                      c.type == 'communications'
                          ? 'Receber novidades por e-mail'
                          : c.label,
                      style: AppText.label,
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Icon(
                          c.granted
                              ? PhosphorIconsBold.checkCircle
                              : PhosphorIconsRegular.xCircle,
                          color: c.granted
                              ? context.eco.primary
                              : context.eco.danger,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(c.label, style: AppText.label),
                              Text(
                                c.granted
                                    ? 'Aceito em ${Dates.date(c.grantedAt)} · versão ${c.documentVersion ?? '-'}'
                                    : 'Não aceito',
                                style: context.mutedText,
                              ),
                            ],
                          ),
                        ),
                        if (_docFor(c.type) != null)
                          TextButton(
                            onPressed: () =>
                                context.push(Routes.legalDoc(_docFor(c.type)!)),
                            child: const Text('Ler'),
                          ),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Data extends StatelessWidget {
  const _Data(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 150, child: Text(label, style: context.mutedText)),
        Expanded(child: Text(value, style: AppText.bodyText)),
      ],
    ),
  );
}
