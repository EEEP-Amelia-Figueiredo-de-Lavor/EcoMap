import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/session.dart';
import '../../profile/presentation/password_confirm.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';
import 'admin_common.dart';

final adminRolesProvider = FutureProvider.autoDispose<List<AdminRole>>(
  (ref) => ref.watch(adminRepositoryProvider).roles(),
);

final _userDetailProvider = FutureProvider.autoDispose
    .family<AdminUserDetail, String>(
      (ref, uuid) => ref.watch(adminRepositoryProvider).user(uuid),
    );

/// Linha de usuário nas listas.
class UserRow extends StatelessWidget {
  const UserRow({super.key, required this.user, required this.onTap});

  final AdminUser user;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            InitialAvatar(name: user.name, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(user.name, style: AppText.listTitle),
                  Text(user.email, style: context.mutedText),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if (user.suspended)
                        TagChip(
                          label: 'Suspenso',
                          icon: PhosphorIconsRegular.prohibit,
                          color: context.eco.danger,
                        ),
                      if (user.roleName != null)
                        TagChip(
                          label: user.roleName!,
                          icon: PhosphorIconsRegular.userGear,
                        ),
                      if (!user.emailVerified)
                        TagChip(
                          label: 'E-mail não confirmado',
                          color: context.eco.muted,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(PhosphorIconsRegular.caretRight),
          ],
        ),
      ),
    );
  }
}

/// Usuários: busca, status e tipo.
class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String? _status;
  String? _type;
  int _refresh = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _open(AdminUser u) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => UserDetailScreen(uuid: u.uuid)),
    );
    if (mounted) setState(() => _refresh++);
  }

  @override
  Widget build(BuildContext context) {
    return PermissionGate(
      permission: 'users.view',
      title: 'Usuários',
      child: EcoPage(
        title: 'Usuários',
        children: [
          SearchPill(
            controller: _search,
            hint: 'Buscar por nome ou e-mail',
            onChanged: (v) {
              _debounce?.cancel();
              _debounce = Timer(
                const Duration(milliseconds: 400),
                () => setState(() => _query = v.trim()),
              );
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final t in const [
                (null, 'Todos'),
                ('citizen', 'Cidadãos'),
                ('admin', 'Administradores'),
              ])
                ChoicePill(
                  label: t.$2,
                  selected: _type == t.$1,
                  onTap: () => setState(() => _type = t.$1),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ChoicePill(
                label: 'Qualquer situação',
                selected: _status == null,
                onTap: () => setState(() => _status = null),
              ),
              for (final e in AdminLabels.userStatus.entries)
                ChoicePill(
                  label: e.value,
                  selected: _status == e.key,
                  onTap: () => setState(() => _status = e.key),
                ),
            ],
          ),
          const SizedBox(height: 12),
          PagedList<AdminUser>(
            resetKey: '$_query|$_status|$_type|$_refresh',
            emptyIcon: PhosphorIconsRegular.users,
            emptyMessage: 'Nenhum usuário encontrado.',
            header: (total) => Text(
              total == 1 ? '1 usuário' : '$total usuários',
              style: context.mutedText,
            ),
            load: (page) => ref
                .read(adminRepositoryProvider)
                .users(
                  search: _query.isEmpty ? null : _query,
                  status: _status,
                  type: _type,
                  page: page,
                ),
            itemBuilder: (context, u, _) =>
                UserRow(user: u, onTap: () => _open(u)),
          ),
        ],
      ),
    );
  }
}

/// Detalhe do usuário, com suspender/reativar e (para administradores)
/// perfil, revogar acesso e desconectar aparelhos.
class UserDetailScreen extends ConsumerWidget {
  const UserDetailScreen({super.key, required this.uuid});

  final String uuid;

  Future<void> _run(
    BuildContext context,
    WidgetRef ref,
    Future<String> Function() action,
  ) async {
    final message = await runSensitive(context, ref, action);
    if (message == null) return;
    ref.invalidate(_userDetailProvider(uuid));
    if (context.mounted && message.isNotEmpty) showMessage(context, message);
  }

  Future<void> _suspend(
    BuildContext context,
    WidgetRef ref,
    AdminUser u,
  ) async {
    final reactivate = u.suspended;
    final reason = await askText(
      context,
      title: reactivate ? 'Reativar conta' : 'Suspender conta',
      label: 'Motivo (fica no histórico):',
      confirmLabel: reactivate ? 'Reativar' : 'Suspender',
      destructive: !reactivate,
    );
    if (reason == null || !context.mounted) return;
    final repo = ref.read(adminRepositoryProvider);
    await _run(
      context,
      ref,
      () => reactivate
          ? repo.reactivateUser(u.uuid, reason)
          : repo.suspendUser(u.uuid, reason),
    );
  }

  Future<void> _changeRole(
    BuildContext context,
    WidgetRef ref,
    AdminUser u,
  ) async {
    final roleId = await pickRole(context, ref, current: u.roleId);
    if (roleId == null || !context.mounted) return;
    await _run(
      context,
      ref,
      () => ref.read(adminRepositoryProvider).grantRole(u.uuid, roleId),
    );
  }

  Future<void> _revoke(BuildContext context, WidgetRef ref, AdminUser u) async {
    final ok = await confirmAction(
      context,
      title: 'Revogar acesso administrativo?',
      message: '${u.name} volta a ser cidadão e é desconectado dos aparelhos.',
      confirmLabel: 'Revogar',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await _run(
      context,
      ref,
      () => ref.read(adminRepositoryProvider).revokeRole(u.uuid),
    );
  }

  Future<void> _disconnect(
    BuildContext context,
    WidgetRef ref,
    AdminUser u,
  ) async {
    final ok = await confirmAction(
      context,
      title: 'Desconectar aparelhos?',
      message: '${u.name} terá de entrar de novo em todos os aparelhos.',
      confirmLabel: 'Desconectar',
      destructive: true,
    );
    if (!ok || !context.mounted) return;
    await _run(
      context,
      ref,
      () => ref.read(adminRepositoryProvider).disconnectDevices(u.uuid),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider).user!;
    final async = ref.watch(_userDetailProvider(uuid));
    return EcoPage(
      title: 'Usuário',
      titleStyle: AppText.sectionTitle,
      children: [
        async.when(
          loading: () => const LoadingMessage(),
          error: (e, _) => ErrorMessage(
            error: e,
            onRetry: () => ref.invalidate(_userDetailProvider(uuid)),
          ),
          data: (d) {
            final u = d.user;
            final isMe = u.uuid == me.uuid;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    InitialAvatar(name: u.name),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(u.name, style: AppText.sectionTitle),
                          Text(u.email, style: context.mutedText),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _Info('Situação', u.statusLabel),
                _Info('Perfil', u.roleName ?? 'Cidadão'),
                _Info('E-mail confirmado', u.emailVerified ? 'Sim' : 'Não'),
                if (u.cpfMasked != null) _Info('CPF', u.cpfMasked!),
                if ((u.phone ?? '').isNotEmpty) _Info('Telefone', u.phone!),
                if (u.isAdmin)
                  _Info(
                    'Verificação em duas etapas',
                    u.twoFactorEnabled ? 'Ativa' : 'Não configurada',
                  ),
                _Info('Cadastro', Dates.date(u.createdAt)),
                _Info(
                  'Último acesso',
                  u.lastLoginAt == null ? '—' : Dates.dateTime(u.lastLoginAt),
                ),
                if (u.devicesCount != null)
                  _Info('Aparelhos conectados', '${u.devicesCount}'),
                if (isMe)
                  const Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: NoticeBox(
                      icon: PhosphorIconsRegular.info,
                      text:
                          'Esta é a sua conta. Altere seus dados pelo Perfil.',
                    ),
                  ),
                if (!isMe && me.can('users.manage')) ...[
                  const SizedBox(height: 16),
                  PillButton(
                    label: u.suspended ? 'Reativar conta' : 'Suspender conta',
                    uppercase: false,
                    variant: u.suspended
                        ? PillVariant.primary
                        : PillVariant.dangerOutline,
                    onPressed: () => _suspend(context, ref, u),
                  ),
                ],
                if (!isMe && me.can('admins.manage')) ...[
                  const SectionTitle('Acesso administrativo'),
                  PillButton(
                    label: u.isAdmin ? 'Trocar perfil' : 'Tornar administrador',
                    uppercase: false,
                    variant: PillVariant.outline,
                    onPressed: () => _changeRole(context, ref, u),
                  ),
                  if (u.isAdmin) ...[
                    const SizedBox(height: 8),
                    PillButton(
                      label: 'Desconectar aparelhos',
                      uppercase: false,
                      variant: PillVariant.outline,
                      onPressed: () => _disconnect(context, ref, u),
                    ),
                    const SizedBox(height: 8),
                    if (d.isLastSystemAdmin)
                      NoticeBox(
                        icon: PhosphorIconsRegular.warning,
                        color: context.eco.danger,
                        text: 'Último administrador do sistema: o acesso não pode ser revogado.',
                      )
                    else
                      PillButton(
                        label: 'Revogar acesso',
                        uppercase: false,
                        variant: PillVariant.danger,
                        onPressed: () => _revoke(context, ref, u),
                      ),
                  ],
                ],
                if (d.consents.isNotEmpty) ...[
                  const SectionTitle('Consentimentos'),
                  for (final c in d.consents)
                    _Info(
                      c.label,
                      [
                        c.granted ? 'Aceito' : 'Não aceito',
                        if (c.documentVersion != null)
                          'versão ${c.documentVersion}',
                        if (c.grantedAt != null) Dates.date(c.grantedAt),
                      ].join(' · '),
                    ),
                ],
                if (d.suggestions.isNotEmpty) ...[
                  const SectionTitle('Sugestões recentes'),
                  for (final s in d.suggestions)
                    _Info(
                      s.name,
                      '${s.statusLabel} · ${Dates.date(s.createdAt)}',
                    ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _Info extends StatelessWidget {
  const _Info(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 150, child: Text(label, style: context.mutedText)),
        Expanded(child: Text(value, style: AppText.bodyText)),
      ],
    ),
  );
}

/// Escolha do perfil administrativo.
Future<int?> pickRole(
  BuildContext context,
  WidgetRef ref, {
  int? current,
}) async {
  final List<AdminRole> roles;
  try {
    roles = await ref.read(adminRolesProvider.future);
  } on ApiException catch (e) {
    if (context.mounted) showError(context, e);
    return null;
  }
  if (!context.mounted) return null;
  return showModalBottomSheet<int>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: ContentWidth(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Escolha o perfil', style: AppText.listTitle),
              const SizedBox(height: 8),
              for (final r in roles)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    r.id == current
                        ? PhosphorIconsFill.checkCircle
                        : PhosphorIconsRegular.circle,
                    color: context.eco.primary,
                  ),
                  title: Text(r.name, style: AppText.label),
                  subtitle: r.description == null
                      ? null
                      : Text(r.description!, style: AppText.small),
                  onTap: () => Navigator.of(context).pop(r.id),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Administradores e perfis.
class AdminsScreen extends ConsumerStatefulWidget {
  const AdminsScreen({super.key});

  @override
  ConsumerState<AdminsScreen> createState() => _AdminsScreenState();
}

class _AdminsScreenState extends ConsumerState<AdminsScreen> {
  int _tab = 0;
  int _refresh = 0;

  Future<void> _openUser(String uuid) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => UserDetailScreen(uuid: uuid)),
    );
    if (mounted) setState(() => _refresh++);
  }

  Future<void> _addAdmin() async {
    final user = await showModalBottomSheet<AdminUser>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _FindUserSheet(),
    );
    if (user == null || !mounted) return;
    final roleId = await pickRole(context, ref);
    if (roleId == null || !mounted) return;
    final message = await runSensitive(
      context,
      ref,
      () => ref.read(adminRepositoryProvider).grantRole(user.uuid, roleId),
    );
    if (message == null || !mounted) return;
    showMessage(context, message);
    setState(() => _refresh++);
  }

  Future<void> _editRole(AdminRole? role) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => RoleEditorScreen(role: role)),
    );
    if (saved == true) ref.invalidate(adminRolesProvider);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider).user!;
    final canAdmins = me.can('admins.manage');
    final canRolesView = me.can('roles.view') || me.can('roles.manage');
    final canRoles = me.can('roles.manage');
    final tabs = [if (canAdmins) 'Administradores', if (canRolesView) 'Perfis'];
    if (tabs.isEmpty) {
      return const PermissionGate(
        permission: 'admins.manage',
        child: SizedBox.shrink(),
      );
    }
    final tab = _tab.clamp(0, tabs.length - 1);
    final showingAdmins = tabs[tab] == 'Administradores';

    return EcoPage(
      title: 'Administradores',
      titleStyle: AppText.sectionTitle,
      trailing: showingAdmins
          ? NewButton(label: 'Adicionar', onPressed: _addAdmin)
          : canRoles
          ? NewButton(onPressed: () => _editRole(null))
          : null,
      children: [
        if (tabs.length > 1) ...[
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < tabs.length; i++)
                ChoicePill(
                  label: tabs[i],
                  selected: tab == i,
                  onTap: () => setState(() => _tab = i),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        if (showingAdmins)
          PagedList<AdminUser>(
            resetKey: 'admins|$_refresh',
            emptyIcon: PhosphorIconsRegular.userGear,
            emptyMessage: 'Nenhum administrador.',
            load: (page) => ref
                .read(adminRepositoryProvider)
                .users(type: 'admin', page: page),
            itemBuilder: (context, u, _) =>
                UserRow(user: u, onTap: () => _openUser(u.uuid)),
          )
        else
          ref
              .watch(adminRolesProvider)
              .when(
                loading: () => const LoadingMessage(),
                error: (e, _) => ErrorMessage(
                  error: e,
                  onRetry: () => ref.invalidate(adminRolesProvider),
                ),
                data: (roles) => Column(
                  children: [
                    for (final r in roles) ...[
                      MenuRow(
                        icon: r.isSystem
                            ? PhosphorIconsRegular.shieldStar
                            : PhosphorIconsRegular.shield,
                        label: r.name,
                        subtitle: [
                          if (r.isSystem) 'Perfil do sistema',
                          '${r.permissions.length} permissões',
                          r.usersCount == 1
                              ? '1 pessoa'
                              : '${r.usersCount} pessoas',
                        ].join(' · '),
                        onTap: canRoles ? () => _editRole(r) : null,
                        showChevron: canRoles,
                      ),
                      const ThinDivider(),
                    ],
                  ],
                ),
              ),
      ],
    );
  }
}

class _FindUserSheet extends ConsumerStatefulWidget {
  const _FindUserSheet();

  @override
  ConsumerState<_FindUserSheet> createState() => _FindUserSheetState();
}

class _FindUserSheetState extends ConsumerState<_FindUserSheet> {
  final _email = TextEditingController();
  List<AdminUser>? _results;
  bool _loading = false;
  Object? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final q = _email.text.trim();
    if (q.length < 3) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(adminRepositoryProvider)
          .users(search: q, type: 'citizen');
      if (mounted) setState(() => _results = page.items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ContentWidth(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Adicionar administrador', style: AppText.listTitle),
              const SizedBox(height: 6),
              Text(
                'A pessoa precisa ter uma conta no EcoMap. Busque pelo e-mail.',
                style: context.mutedText,
              ),
              const SizedBox(height: 12),
              PillField(
                label: 'E-mail:',
                controller: _email,
                autofocus: true,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
              ),
              const SizedBox(height: 10),
              PillButton(
                label: 'Buscar',
                compact: true,
                loading: _loading,
                onPressed: _search,
              ),
              const SizedBox(height: 8),
              if (_error != null)
                Text(friendlyError(_error!), style: context.errorText)
              else if (results != null && results.isEmpty)
                Text(
                  'Nenhuma conta de cidadão encontrada.',
                  style: context.mutedText,
                )
              else if (results != null)
                for (final u in results)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: InitialAvatar(name: u.name, size: 40),
                    title: Text(u.name, style: AppText.label),
                    subtitle: Text(u.email, style: AppText.small),
                    onTap: () => Navigator.of(context).pop(u),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Criar/editar perfil: permissões agrupadas com chaves.
class RoleEditorScreen extends ConsumerStatefulWidget {
  const RoleEditorScreen({super.key, this.role});

  final AdminRole? role;

  @override
  ConsumerState<RoleEditorScreen> createState() => _RoleEditorScreenState();
}

class _RoleEditorScreenState extends ConsumerState<RoleEditorScreen> {
  late final _name = TextEditingController(text: widget.role?.name ?? '');
  late final _description = TextEditingController(
    text: widget.role?.description ?? '',
  );
  late final Set<String> _permissions = {...?widget.role?.permissions};
  List<PermissionInfo>? _catalog;
  Object? _error;
  bool _saving = false;
  Map<String, String?> _errors = const {};

  bool get _locked => widget.role?.isSystem ?? false;

  @override
  void initState() {
    super.initState();
    _loadCatalog();
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _loadCatalog() async {
    setState(() => _error = null);
    try {
      final list = await ref.read(adminRepositoryProvider).permissions();
      if (mounted) setState(() => _catalog = list);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 3) {
      setState(() => _errors = {'name': 'Informe o nome (mín. 3 caracteres).'});
      return;
    }
    setState(() {
      _saving = true;
      _errors = const {};
    });
    final result = await runSensitive(
      context,
      ref,
      () => ref.read(adminRepositoryProvider).saveRole(widget.role?.id, {
        'name': _name.text.trim(),
        'description': _description.text.trim().isEmpty
            ? null
            : _description.text.trim(),
        'permissions': _permissions.toList(),
      }),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (result != null) {
      showMessage(context, 'Perfil salvo.');
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _delete() async {
    final role = widget.role!;
    final ok = await confirmAction(
      context,
      title: 'Excluir perfil?',
      message: role.usersCount > 0
          ? 'O perfil "${role.name}" tem ${role.usersCount} pessoa(s). Mude o perfil delas antes de excluir.'
          : 'O perfil "${role.name}" será removido.',
      confirmLabel: 'Excluir',
      destructive: true,
    );
    if (!ok || !mounted) return;
    final done = await runSensitive(context, ref, () async {
      await ref.read(adminRepositoryProvider).deleteRole(role.id);
      return true;
    });
    if (done == true && mounted) {
      showMessage(context, 'Perfil excluído.');
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = _catalog;
    final groups = <String, List<PermissionInfo>>{};
    for (final p in catalog ?? const <PermissionInfo>[]) {
      groups.putIfAbsent(p.group, () => []).add(p);
    }
    return EcoPage(
      title: widget.role == null ? 'Novo perfil' : 'Editar perfil',
      titleStyle: AppText.sectionTitle,
      bottom: _locked
          ? null
          : Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: PillButton(
                label: 'Salvar',
                loading: _saving,
                onPressed: _save,
              ),
            ),
      children: [
        if (_locked)
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: NoticeBox(
              icon: PhosphorIconsRegular.lockKey,
              text: 'Perfil do sistema: tem todas as permissões e não pode ser alterado.',
            ),
          ),
        PillField(
          label: 'Nome:',
          controller: _name,
          enabled: !_locked,
          maxLength: 80,
          errorText: _errors['name'],
        ),
        const SizedBox(height: 10),
        PillField(
          label: 'Descrição (opcional):',
          controller: _description,
          enabled: !_locked,
          maxLength: 255,
        ),
        const SectionTitle('Permissões'),
        if (_error != null)
          ErrorMessage(error: _error!, onRetry: _loadCatalog)
        else if (catalog == null)
          const LoadingMessage()
        else
          for (final g in groups.entries)
            FormSection(
              title: g.key,
              badge: Text(
                '${g.value.where((p) => _permissions.contains(p.slug)).length}/${g.value.length}',
                style: AppText.small,
              ),
              children: [
                for (final p in g.value)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _permissions.contains(p.slug),
                    title: Text(p.description, style: AppText.bodyText),
                    onChanged: _locked
                        ? null
                        : (v) => setState(
                            () => v
                                ? _permissions.add(p.slug)
                                : _permissions.remove(p.slug),
                          ),
                  ),
              ],
            ),
        if (widget.role != null && !_locked) ...[
          const SizedBox(height: 16),
          PillButton(
            label: 'Excluir perfil',
            uppercase: false,
            variant: PillVariant.dangerOutline,
            onPressed: _delete,
          ),
        ],
      ],
    );
  }
}
