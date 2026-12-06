import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../app/routes.dart';
import '../../../core/map/eco_map_view.dart';
import '../../../core/map/geo.dart';
import '../../../core/map/marker_painter.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/palette.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/pill_field.dart';
import '../../../core/widgets/states.dart';
import '../../auth/presentation/session.dart';
import '../../map/data/map_repository.dart';
import '../../map/presentation/address_search_sheet.dart';
import '../../map/presentation/location_controller.dart';
import '../data/suggestion_repository.dart';
import 'point_form.dart';

/// "Sugerir ponto" (seção 7.11): onde fica → o que aceita → horário e contato.
class SuggestPointScreen extends ConsumerStatefulWidget {
  const SuggestPointScreen({super.key});

  @override
  ConsumerState<SuggestPointScreen> createState() => _SuggestPointScreenState();
}

class _SuggestPointScreenState extends ConsumerState<SuggestPointScreen> {
  final _draft = PointDraft();
  final _map = EcoMapController();
  int _step = 1;
  bool _sending = false;
  bool _sent = false;
  bool _geocoding = false;
  String? _geocodeMessage;
  Map<String, String?> _errors = {};
  String? _general;
  Timer? _debounce;
  int _geoRequest = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(mapLocationProvider.notifier).ensure());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _draft.dispose();
    super.dispose();
  }

  void _onCameraIdle(MapCamera camera) {
    _draft.position = camera.center;
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 600),
      () => _reverse(camera.center),
    );
  }

  Future<void> _reverse(GeoPoint p) async {
    final id = ++_geoRequest;
    setState(() {
      _geocoding = true;
      _geocodeMessage = null;
    });
    try {
      final address = await ref.read(mapRepositoryProvider).reverseGeocode(p);
      if (!mounted || id != _geoRequest) return;
      setState(() => _draft.applyAddress(address));
    } on ApiException catch (e) {
      if (mounted && id == _geoRequest) {
        setState(
          () => _geocodeMessage = e.statusCode == 503 || e.statusCode == 422
              ? 'Não foi possível preencher o endereço automaticamente. Preencha abaixo.'
              : e.userMessage,
        );
      }
    } finally {
      if (mounted && id == _geoRequest) setState(() => _geocoding = false);
    }
  }

  Future<void> _searchAddress() async {
    final pick = await showAddressSearch(
      context,
      near: ref.read(mapLocationProvider).center,
    );
    if (pick == null || !mounted) return;
    ref.read(mapLocationProvider.notifier).setManual(pick.position, pick.label);
    _map.moveCamera(pick.position, zoom: 17);
    setState(() {
      _draft.position = pick.position;
      _draft.applyAddress(pick.address);
    });
  }

  bool _validateStep1() {
    final e = <String, String?>{};
    if (_draft.position == null) {
      _general = 'Arraste o mapa até o local do ponto.';
    }
    if (_draft.street.text.trim().isEmpty) e['street'] = 'Informe a rua.';
    if (_draft.city.text.trim().isEmpty) e['city'] = 'Informe a cidade.';
    if (!RegExp(r'^[A-Za-z]{2}$').hasMatch(_draft.state.text.trim())) {
      e['state'] = 'Use a sigla (ex.: CE).';
    }
    final cep = _draft.postalCode.text.trim();
    if (cep.isNotEmpty && !RegExp(r'^\d{5}-?\d{3}$').hasMatch(cep)) {
      e['postal_code'] = 'CEP com 8 números.';
    }
    setState(() => _errors = e);
    return e.isEmpty && _draft.position != null;
  }

  bool _validateStep2() {
    final e = <String, String?>{};
    if (_draft.name.text.trim().length < 3) {
      e['name'] = 'Digite o nome do local.';
    }
    if (_draft.categories.isEmpty) {
      e['categories'] = 'Escolha ao menos uma categoria aceita.';
    }
    setState(() => _errors = e);
    return e.isEmpty;
  }

  void _next() {
    setState(() => _general = null);
    if (_validateStep1()) setState(() => _step = 2);
  }

  Future<void> _send() async {
    final scheduleError = _draft.scheduleError();
    setState(() {
      _errors = {'schedules': scheduleError};
      _general = null;
    });
    if (scheduleError != null) return;
    setState(() => _sending = true);
    try {
      await ref
          .read(suggestionRepositoryProvider)
          .create(_draft.toPayload(includeDescription: false));
      await ref.read(sessionProvider.notifier).refreshUser();
      if (mounted) setState(() => _sent = true);
    } on ApiException catch (e) {
      if (!mounted) return;
      final fields = {
        for (final f in [
          'name',
          'point_type',
          'street',
          'number',
          'complement',
          'neighborhood',
          'city',
          'state',
          'postal_code',
          'latitude',
          'categories',
          'schedules',
          'phone',
          'website',
        ])
          f: e.fieldError(f),
      };
      setState(() {
        _errors = fields;
        _general = e.fieldErrors.isEmpty ? e.userMessage : null;
        if (const [
          'street',
          'city',
          'state',
          'postal_code',
          'latitude',
        ].any((f) => fields[f] != null)) {
          _step = 1;
        } else if (const [
          'name',
          'point_type',
          'categories',
        ].any((f) => fields[f] != null)) {
          _step = 2;
        }
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(sessionProvider).user;
    if (user != null && !user.emailVerified) return _needsVerification();
    if (_sent) return _success();

    final e = context.eco;
    return EcoPage(
      title: 'Novo ponto de coleta',
      onBack: _step > 1 ? () => setState(() => _step -= 1) : null,
      children: [
        Text(
          'Nossa equipe confere os dados antes de o ponto aparecer no mapa.',
          style: AppText.small.copyWith(color: e.muted),
        ),
        const SizedBox(height: 16),
        Semantics(
          label: 'Passo $_step de 3',
          excludeSemantics: true,
          child: Row(
            children: [
              for (var i = 1; i <= 3; i++) ...[
                Expanded(
                  child: Container(
                    height: 5,
                    decoration: BoxDecoration(
                      color: i <= _step ? e.primary : e.line,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
                if (i < 3) const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'PASSO $_step DE 3',
          style: SignText.label.copyWith(color: e.muted),
        ),
        const SizedBox(height: 2),
        Text(switch (_step) {
          1 => 'Onde fica',
          2 => 'O que aceita',
          _ => 'Horário e contato (opcional)',
        }, style: AppText.sectionTitle.copyWith(color: e.ink)),
        const SizedBox(height: 14),
        ...switch (_step) {
          1 => _stepWhere(),
          2 => _stepWhat(),
          _ => _stepWhen(),
        },
        if (_general != null) ...[
          const SizedBox(height: 12),
          NoticeBox(
            icon: PhosphorIconsRegular.warningCircle,
            color: e.danger,
            text: _general!,
          ),
        ],
      ],
    );
  }

  List<Widget> _stepWhere() {
    final location = ref.watch(mapLocationProvider);
    final center = location.center;
    return [
      const Text(
        'Arraste o mapa até o local do ponto',
        style: AppText.bodyText,
      ),
      const SizedBox(height: 10),
      SizedBox(
        height: 320,
        child: MapFrame(
          child: center == null
              ? (location.loading || location.status == null
                    ? const LoadingMessage(text: 'Buscando sua localização…')
                    : StateMessage(
                        icon: PhosphorIconsRegular.mapPinSimpleArea,
                        message: 'Sem acesso à sua localização. Busque o endereço do ponto.',
                        actionLabel: 'Buscar endereço',
                        onAction: _searchAddress,
                      ))
              : Stack(
                  children: [
                    Positioned.fill(
                      child: EcoMapView(
                        EcoMapProps(
                          initialCenter: _draft.position ?? center,
                          initialZoom: 17,
                          controller: _map,
                          userLocation: location.device,
                          onCameraIdle: _onCameraIdle,
                        ),
                      ),
                    ),
                    // Pino fixo no centro: quem se move é o mapa.
                    IgnorePointer(
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 52),
                          child: MapPinIcon(
                            color: context.eco.primary,
                            width: 40,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _searchAddress,
          icon: const Icon(PhosphorIconsRegular.magnifyingGlass, size: 18),
          label: const Text('Buscar por endereço'),
        ),
      ),
      if (_geocoding)
        const Padding(
          padding: EdgeInsets.only(bottom: 8),
          child: LinearProgressIndicator(minHeight: 3),
        ),
      if (_geocodeMessage != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(_geocodeMessage!, style: context.mutedText),
        ),
      AddressFields(draft: _draft, errors: _errors),
      const SizedBox(height: 24),
      Center(
        child: PillButton(label: 'Continuar', onPressed: _next),
      ),
    ];
  }

  List<Widget> _stepWhat() {
    final categories = ref.watch(wasteCategoriesProvider);
    return [
      PillField(
        label: 'Nome do local:',
        controller: _draft.name,
        textCapitalization: TextCapitalization.sentences,
        errorText: _errors['name'],
      ),
      const SizedBox(height: 12),
      PointTypeField(
        value: _draft.pointType,
        errorText: _errors['point_type'],
        onChanged: (v) => setState(() => _draft.pointType = v),
      ),
      const SizedBox(height: 18),
      const Text('O que o local aceita:', style: AppText.label),
      const SizedBox(height: 10),
      categories.when(
        loading: () => const LoadingMessage(),
        error: (e, _) => ErrorMessage(
          error: e,
          onRetry: () => ref.invalidate(wasteCategoriesProvider),
        ),
        data: (list) => CategoryMultiSelect(
          categories: list,
          draft: _draft,
          errorText: _errors['categories'],
          onChanged: () => setState(() {}),
        ),
      ),
      const SizedBox(height: 24),
      Center(
        child: PillButton(
          label: 'Continuar',
          onPressed: () {
            if (_validateStep2()) setState(() => _step = 3);
          },
        ),
      ),
    ];
  }

  List<Widget> _stepWhen() {
    return [
      ScheduleEditor(
        draft: _draft,
        errorText: _errors['schedules'],
        onChanged: () => setState(() {}),
      ),
      const SizedBox(height: 18),
      PillField(
        label: 'Telefone (opcional):',
        controller: _draft.phone,
        keyboardType: TextInputType.phone,
        errorText: _errors['phone'],
      ),
      const SizedBox(height: 12),
      PillField(
        label: 'Site (opcional):',
        controller: _draft.website,
        keyboardType: TextInputType.url,
        errorText: _errors['website'],
      ),
      const SizedBox(height: 28),
      Center(
        child: PillButton(
          label: 'Enviar sugestão',
          loading: _sending,
          onPressed: _send,
        ),
      ),
    ];
  }

  Widget _needsVerification() => EcoPage(
    title: 'Novo ponto de coleta',
    leaves: true,
    children: [
      const SizedBox(height: 12),
      const NoticeBox(
        icon: PhosphorIconsRegular.envelopeSimple,
        text: 'Para cadastrar pontos, confirme seu e-mail. Assim a equipe consegue falar com você se precisar.',
      ),
      const SizedBox(height: 24),
      Center(
        child: PillButton(
          label: 'Confirmar e-mail',
          onPressed: () => context.push(Routes.verifyEmail),
        ),
      ),
    ],
  );

  Widget _success() => EcoPage(
    title: 'Sugestão enviada!',
    leaves: true,
    showBack: false,
    children: [
      const SizedBox(height: 12),
      Icon(
        PhosphorIconsRegular.sealCheck,
        size: 72,
        color: context.eco.primary,
      ),
      const SizedBox(height: 16),
      const Text(
        'Nossa equipe vai conferir as informações antes de o ponto aparecer no mapa. Você acompanha em Minhas sugestões.',
        style: AppText.reading,
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 28),
      Center(
        child: PillButton(
          label: 'Minhas sugestões',
          onPressed: () => context.pushReplacement(Routes.suggestions),
        ),
      ),
      const SizedBox(height: 10),
      Center(
        child: TextButton(
          onPressed: () => context.go(Routes.home),
          child: const Text('Voltar ao mapa'),
        ),
      ),
    ],
  );
}
