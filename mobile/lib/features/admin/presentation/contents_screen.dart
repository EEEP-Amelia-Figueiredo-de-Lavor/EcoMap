import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/palette.dart';
import '../../../core/utils/dates.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/markdown_view.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../../core/widgets/states.dart';
import '../../content/data/content_repository.dart';
import '../data/admin_repository.dart';
import '../domain/admin_models.dart';
import 'admin_common.dart';

final adminContentCategoriesProvider =
    FutureProvider.autoDispose<List<ContentCategory>>(
      (ref) => ref.watch(adminRepositoryProvider).contentCategories(),
    );

Color _contentStatusColor(BuildContext context, String? s) => switch (s) {
  'published' => context.eco.primary,
  'archived' => context.eco.muted,
  _ => context.eco.ink,
};

/// Conteúdos educativos: lista com busca, status e categoria.
class ContentsScreen extends ConsumerStatefulWidget {
  const ContentsScreen({super.key});

  @override
  ConsumerState<ContentsScreen> createState() => _ContentsScreenState();
}

class _ContentsScreenState extends ConsumerState<ContentsScreen> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _query = '';
  String? _status;
  String? _category;
  int _refresh = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _edit(String? uuid) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ContentEditorScreen(uuid: uuid)),
    );
    if (mounted) setState(() => _refresh++);
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(adminContentCategoriesProvider).value ?? [];
    return PermissionGate(
      permission: 'contents.manage',
      title: 'Conteúdos',
      child: EcoPage(
        title: 'Conteúdos',
        trailing: NewButton(onPressed: () => _edit(null)),
        children: [
          SearchPill(
            controller: _search,
            hint: 'Buscar por título',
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
              ChoicePill(
                label: 'Todos',
                selected: _status == null,
                onTap: () => setState(() => _status = null),
              ),
              for (final e in AdminLabels.contentStatus.entries)
                ChoicePill(
                  label: e.value,
                  selected: _status == e.key,
                  onTap: () => setState(() => _status = e.key),
                ),
            ],
          ),
          if (categories.isNotEmpty) ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String?>(
              initialValue: _category,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Categoria'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Todas')),
                for (final c in categories)
                  DropdownMenuItem(value: c.slug, child: Text(c.name)),
              ],
              onChanged: (v) => setState(() => _category = v),
            ),
          ],
          const SizedBox(height: 12),
          PagedList<EducationalContent>(
            resetKey: '$_query|$_status|$_category|$_refresh',
            emptyIcon: PhosphorIconsRegular.article,
            emptyMessage: 'Nenhum conteúdo encontrado.',
            load: (page) => ref
                .read(adminRepositoryProvider)
                .contents(
                  search: _query.isEmpty ? null : _query,
                  status: _status,
                  category: _category,
                  page: page,
                ),
            itemBuilder: (context, c, _) => InkWell(
              onTap: () => _edit(c.uuid),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.title, style: AppText.listTitle),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              TagChip(
                                label:
                                    c.statusLabel ??
                                    AdminLabels.contentStatus[c.statusValue] ??
                                    '',
                                color: _contentStatusColor(
                                  context,
                                  c.statusValue,
                                ),
                              ),
                              if (c.categoryName != null)
                                Text(c.categoryName!, style: AppText.small),
                              if (c.updatedAt != null)
                                Text(
                                  'Atualizado ${Dates.relative(c.updatedAt)}',
                                  style: AppText.small,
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
            ),
          ),
        ],
      ),
    );
  }
}

/// Editor de conteúdo: Markdown com abas "Escrever" e "Visualizar".
class ContentEditorScreen extends ConsumerStatefulWidget {
  const ContentEditorScreen({super.key, this.uuid});

  final String? uuid;

  @override
  ConsumerState<ContentEditorScreen> createState() =>
      _ContentEditorScreenState();
}

class _ContentEditorScreenState extends ConsumerState<ContentEditorScreen> {
  final _title = TextEditingController();
  final _summary = TextEditingController();
  final _body = TextEditingController();
  final _source = TextEditingController();
  final _reading = TextEditingController();
  String? _category;
  EducationalContent? _content;
  bool _loading = false;
  bool _saving = false;
  bool _preview = false;
  bool _uploading = false;
  Object? _error;
  Map<String, String?> _errors = const {};

  String? get _uuid => _content?.uuid ?? widget.uuid;

  @override
  void initState() {
    super.initState();
    if (widget.uuid != null) _load();
  }

  @override
  void dispose() {
    for (final t in [_title, _summary, _body, _source, _reading]) {
      t.dispose();
    }
    super.dispose();
  }

  void _fill(EducationalContent c) {
    _content = c;
    _title.text = c.title;
    _summary.text = c.summary;
    _body.text = c.body ?? '';
    _source.text = c.sourceReference ?? '';
    _reading.text = c.readingTimeMinutes?.toString() ?? '';
    _category = c.categorySlug;
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final c = await ref.read(adminRepositoryProvider).content(widget.uuid!);
      if (mounted) setState(() => _fill(c));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String? _opt(TextEditingController t) =>
      t.text.trim().isEmpty ? null : t.text.trim();

  Future<void> _save() async {
    final errors = <String, String?>{
      if (_category == null) 'content_category': 'Escolha a categoria.',
      if (_title.text.trim().length < 3) 'title': 'Informe o título.',
      if (_body.text.trim().length < 20)
        'body': 'Escreva o texto (mín. 20 caracteres).',
    };
    setState(() => _errors = errors);
    if (errors.isNotEmpty) {
      if (errors.containsKey('body')) setState(() => _preview = false);
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await ref.read(adminRepositoryProvider).saveContent(_uuid, {
        'content_category': _category,
        'title': _title.text.trim(),
        'summary': _opt(_summary),
        'body': _body.text,
        'source_reference': _opt(_source),
        'reading_time_minutes': int.tryParse(_reading.text.trim()),
      });
      if (!mounted) return;
      setState(() => _fill(saved));
      showMessage(context, 'Conteúdo salvo.');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isValidation) {
        setState(
          () => _errors = {
            for (final k in e.fieldErrors.keys) k: e.fieldError(k),
          },
        );
      }
      showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setStatus(String status) async {
    try {
      final c = await ref
          .read(adminRepositoryProvider)
          .setContentStatus(_uuid!, status);
      if (!mounted) return;
      setState(() => _fill(c));
      showMessage(
        context,
        'Conteúdo ${(AdminLabels.contentStatus[status] ?? status).toLowerCase()}.',
      );
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _pickCover() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 2000,
      imageQuality: 85,
    );
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final form = FormData.fromMap({
        'cover': MultipartFile.fromBytes(
          await file.readAsBytes(),
          filename: file.name,
        ),
      });
      final c = await ref
          .read(adminRepositoryProvider)
          .uploadCover(_uuid!, form);
      if (!mounted) return;
      setState(() => _fill(c));
      showMessage(context, 'Capa atualizada.');
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removeCover() async {
    try {
      final c = await ref.read(adminRepositoryProvider).removeCover(_uuid!);
      if (!mounted) return;
      setState(() => _fill(c));
      showMessage(context, 'Capa removida.');
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: 'Excluir conteúdo?',
      message: '"${_content!.title}" será removido.',
      confirmLabel: 'Excluir',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(adminRepositoryProvider).deleteContent(_uuid!);
      if (!mounted) return;
      showMessage(context, 'Conteúdo excluído.');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.uuid == null && _content == null
        ? 'Novo conteúdo'
        : 'Editar conteúdo';
    if (_error != null) {
      return EcoPage(
        title: title,
        titleStyle: AppText.sectionTitle,
        children: [ErrorMessage(error: _error!, onRetry: _load)],
      );
    }
    if (_loading) {
      return EcoPage(
        title: title,
        titleStyle: AppText.sectionTitle,
        children: const [LoadingMessage()],
      );
    }
    final categories = ref.watch(adminContentCategoriesProvider).value ?? [];
    final content = _content;
    final status = content?.statusValue;

    return EcoPage(
      title: title,
      titleStyle: AppText.sectionTitle,
      bottom: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: PillButton(label: 'Salvar', loading: _saving, onPressed: _save),
      ),
      children: [
        if (content != null) ...[
          Row(
            children: [
              TagChip(
                label:
                    content.statusLabel ??
                    AdminLabels.contentStatus[status] ??
                    '',
                color: _contentStatusColor(context, status),
              ),
              const Spacer(),
              if (status != 'published')
                PillButton(
                  label: 'Publicar',
                  compact: true,
                  uppercase: false,
                  onPressed: () => _setStatus('published'),
                ),
              if (status == 'published')
                PillButton(
                  label: 'Voltar a rascunho',
                  compact: true,
                  uppercase: false,
                  variant: PillVariant.outline,
                  onPressed: () => _setStatus('draft'),
                ),
              if (status != 'archived') ...[
                const SizedBox(width: 6),
                PillButton(
                  label: 'Arquivar',
                  compact: true,
                  uppercase: false,
                  variant: PillVariant.outline,
                  onPressed: () => _setStatus('archived'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
        ],
        const Text('Categoria:', style: AppText.label),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          initialValue: categories.any((c) => c.slug == _category)
              ? _category
              : null,
          isExpanded: true,
          decoration: InputDecoration(errorText: _errors['content_category']),
          items: [
            for (final c in categories)
              DropdownMenuItem(value: c.slug, child: Text(c.name)),
          ],
          onChanged: (v) => setState(() => _category = v),
        ),
        const SizedBox(height: 10),
        PillField(
          label: 'Título:',
          controller: _title,
          maxLength: 200,
          errorText: _errors['title'],
        ),
        const SizedBox(height: 10),
        PillField(
          label: 'Resumo (opcional):',
          controller: _summary,
          minLines: 2,
          maxLines: 4,
          maxLength: 500,
          errorText: _errors['summary'],
        ),
        const SectionTitle('Texto'),
        Row(
          children: [
            ChoicePill(
              label: 'Escrever',
              selected: !_preview,
              onTap: () => setState(() => _preview = false),
            ),
            const SizedBox(width: 8),
            ChoicePill(
              label: 'Visualizar',
              selected: _preview,
              onTap: () => setState(() => _preview = true),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_preview)
          Container(
            constraints: const BoxConstraints(minHeight: 200),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: context.eco.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.eco.line),
            ),
            child: _body.text.trim().isEmpty
                ? Text('Nada escrito ainda.', style: context.mutedText)
                : MarkdownView(_body.text),
          )
        else
          PillField(
            label: 'Markdown (títulos com #, listas com -, **negrito**):',
            controller: _body,
            minLines: 10,
            maxLines: 24,
            keyboardType: TextInputType.multiline,
            errorText: _errors['body'],
          ),
        const SizedBox(height: 10),
        PillField(
          label: 'Fonte (opcional):',
          controller: _source,
          maxLength: 500,
          errorText: _errors['source_reference'],
        ),
        const SizedBox(height: 10),
        PillField(
          label: 'Tempo de leitura em minutos (opcional):',
          controller: _reading,
          keyboardType: TextInputType.number,
          maxLength: 3,
          errorText: _errors['reading_time_minutes'],
        ),
        const SectionTitle('Capa'),
        if (content == null)
          Text(
            'Salve o conteúdo para adicionar uma imagem de capa.',
            style: context.mutedText,
          )
        else ...[
          if (content.coverUrl != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Image.network(
                  content.coverUrl!,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => ColoredBox(
                    color: context.eco.surface,
                    child: const Center(
                      child: Icon(PhosphorIconsRegular.imageBroken, size: 40),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              PillButton(
                label: content.coverUrl == null
                    ? 'Escolher imagem'
                    : 'Trocar imagem',
                compact: true,
                uppercase: false,
                variant: PillVariant.outline,
                icon: PhosphorIconsRegular.image,
                loading: _uploading,
                onPressed: _pickCover,
              ),
              if (content.coverUrl != null)
                PillButton(
                  label: 'Remover capa',
                  compact: true,
                  uppercase: false,
                  variant: PillVariant.dangerOutline,
                  onPressed: _removeCover,
                ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('JPG, PNG ou WebP.', style: AppText.small),
          ),
          const SizedBox(height: 24),
          PillButton(
            label: 'Excluir conteúdo',
            variant: PillVariant.danger,
            uppercase: false,
            onPressed: _delete,
          ),
        ],
      ],
    );
  }
}

/// Categorias de conteúdo.
class ContentCategoriesScreen extends ConsumerWidget {
  const ContentCategoriesScreen({super.key});

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    ContentCategory? c,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ContentCategorySheet(category: c),
    );
    if (saved == true) {
      ref.invalidate(adminContentCategoriesProvider);
      ref.invalidate(contentCategoriesProvider);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminContentCategoriesProvider);
    return PermissionGate(
      permission: 'content_categories.manage',
      title: 'Categorias de conteúdo',
      child: EcoPage(
        title: 'Categorias de conteúdo',
        titleStyle: AppText.sectionTitle,
        trailing: NewButton(onPressed: () => _edit(context, ref, null)),
        children: [
          async.when(
            loading: () => const LoadingMessage(),
            error: (e, _) => ErrorMessage(
              error: e,
              onRetry: () => ref.invalidate(adminContentCategoriesProvider),
            ),
            data: (list) => list.isEmpty
                ? const StateMessage(
                    icon: PhosphorIconsRegular.bookmarks,
                    message: 'Nenhuma categoria cadastrada.',
                  )
                : Column(
                    children: [
                      for (final c in list) ...[
                        MenuRow(
                          icon: PhosphorIconsRegular.bookmarkSimple,
                          label: c.name,
                          subtitle: [
                            if (!c.isActive) 'Inativa',
                            if (c.contentsCount != null)
                              '${c.contentsCount} conteúdos',
                            'Ordem ${c.sortOrder}',
                          ].join(' · '),
                          onTap: () => _edit(context, ref, c),
                        ),
                        const ThinDivider(),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _ContentCategorySheet extends ConsumerStatefulWidget {
  const _ContentCategorySheet({this.category});

  final ContentCategory? category;

  @override
  ConsumerState<_ContentCategorySheet> createState() =>
      _ContentCategorySheetState();
}

class _ContentCategorySheetState extends ConsumerState<_ContentCategorySheet> {
  late final c = widget.category;
  late final _name = TextEditingController(text: c?.name ?? '');
  late final _description = TextEditingController(text: c?.description ?? '');
  late final _order = TextEditingController(text: '${c?.sortOrder ?? 0}');
  late bool _active = c?.isActive ?? true;
  bool _saving = false;
  Map<String, String?> _errors = const {};

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    _order.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_name.text.trim().length < 2) {
      setState(() => _errors = {'name': 'Informe o nome.'});
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(adminRepositoryProvider).saveContentCategory(c?.slug, {
        'name': _name.text.trim(),
        'description': _description.text.trim().isEmpty
            ? null
            : _description.text.trim(),
        'sort_order': int.tryParse(_order.text.trim()) ?? 0,
        'is_active': _active,
      });
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(
        () =>
            _errors = {for (final k in e.fieldErrors.keys) k: e.fieldError(k)},
      );
      showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: 'Excluir categoria?',
      message:
          'A categoria "${c!.name}" será removida. Categorias com conteúdos não podem ser excluídas.',
      confirmLabel: 'Excluir',
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(adminRepositoryProvider).deleteContentCategory(c!.slug);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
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
              Text(
                c == null ? 'Nova categoria' : 'Editar categoria',
                style: AppText.listTitle,
              ),
              const SizedBox(height: 12),
              PillField(
                label: 'Nome:',
                controller: _name,
                maxLength: 120,
                errorText: _errors['name'] ?? _errors['slug'],
              ),
              const SizedBox(height: 10),
              PillField(
                label: 'Descrição (opcional):',
                controller: _description,
                minLines: 2,
                maxLines: 4,
                maxLength: 2000,
                errorText: _errors['description'],
              ),
              const SizedBox(height: 10),
              PillField(
                label: 'Ordem de exibição:',
                controller: _order,
                keyboardType: TextInputType.number,
                errorText: _errors['sort_order'],
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _active,
                title: const Text('Ativa', style: AppText.label),
                onChanged: (v) => setState(() => _active = v),
              ),
              const SizedBox(height: 8),
              PillButton(label: 'Salvar', loading: _saving, onPressed: _save),
              if (c != null) ...[
                const SizedBox(height: 8),
                PillButton(
                  label: 'Excluir',
                  variant: PillVariant.dangerOutline,
                  uppercase: false,
                  onPressed: _delete,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
