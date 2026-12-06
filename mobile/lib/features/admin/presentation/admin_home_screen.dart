import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/widgets/b_shell.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/session.dart';
import '../data/admin_repository.dart';

/// Início da área administrativa (seção 8.2).
class AdminHomeScreen extends ConsumerWidget {
  const AdminHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user!;
    final dashboard = ref.watch(adminDashboardProvider);
    final d = dashboard.value;

    final sections = <(String, IconData, String, String)>[
      (
        'Aprovações',
        PhosphorIconsRegular.sealCheck,
        'collection_points.review',
        'approvals',
      ),
      (
        'Pontos de coleta',
        PhosphorIconsRegular.mapPin,
        'collection_points.view',
        'points',
      ),
      (
        'Categorias de resíduos',
        PhosphorIconsRegular.recycle,
        'waste_categories.manage',
        'waste-categories',
      ),
      (
        'Conteúdos',
        PhosphorIconsRegular.article,
        'contents.manage',
        'contents',
      ),
      (
        'Categorias de conteúdo',
        PhosphorIconsRegular.bookmarks,
        'content_categories.manage',
        'content-categories',
      ),
      ('Usuários', PhosphorIconsRegular.users, 'users.view', 'users'),
      (
        'Administradores e perfis',
        PhosphorIconsRegular.userGear,
        'admins.manage|roles.view|roles.manage',
        'admins',
      ),
      (
        'Histórico de atividades',
        PhosphorIconsRegular.clockCounterClockwise,
        'activity_logs.view',
        'activity',
      ),
      (
        'Configurações',
        PhosphorIconsRegular.gear,
        'settings.manage',
        'settings',
      ),
      (
        'Estatísticas',
        PhosphorIconsRegular.chartBar,
        'statistics.view',
        'statistics',
      ),
    ];

    bool allowed(String perm) => perm.split('|').any(user.can);

    return BShell(
      current: BDestination.admin,
      child: EcoPage(
        showBack: false,
        title: 'Administração',
        children: [
          if (dashboard.hasError)
            ErrorMessage(
              error: dashboard.error!,
              onRetry: () => ref.invalidate(adminDashboardProvider),
            )
          else
            SizedBox(
              height: 104,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _Indicator(
                    label: 'Aguardando aprovação',
                    value: d?.pendingSuggestions,
                    highlight: true,
                    onTap: user.can('collection_points.review')
                        ? () => context.push('${Routes.admin}/approvals')
                        : null,
                  ),
                  _Indicator(label: 'Usuários cadastrados', value: d?.users),
                  _Indicator(label: 'Pontos ativos', value: d?.activePoints),
                  _Indicator(
                    label: 'Conteúdos publicados',
                    value: d?.publishedContents,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          for (final s in sections)
            if (allowed(s.$3)) ...[
              MenuRow(
                icon: s.$2,
                label: s.$1,
                trailing:
                    s.$4 == 'approvals' && (d?.pendingSuggestions ?? 0) > 0
                    ? Container(
                        margin: const EdgeInsets.only(right: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: context.eco.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${d!.pendingSuggestions}',
                          style: AppText.small.copyWith(
                            color: context.eco.onPrimary,
                          ),
                        ),
                      )
                    : null,
                onTap: () => context.push('${Routes.admin}/${s.$4}'),
              ),
              const ThinDivider(),
            ],
        ],
      ),
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator({
    required this.label,
    required this.value,
    this.highlight = false,
    this.onTap,
  });

  final String label;
  final int? value;
  final bool highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fg = highlight ? context.eco.onPrimary : context.eco.ink;
    return Padding(
      padding: const EdgeInsets.only(right: 10),
      child: Material(
        color: highlight ? context.eco.primary : context.eco.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: context.eco.line),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            width: 150,
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  value?.toString() ?? '–',
                  style: AppText.screenTitle.copyWith(color: fg, fontSize: 30),
                ),
                Text(
                  label,
                  style: AppText.small.copyWith(color: fg),
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
