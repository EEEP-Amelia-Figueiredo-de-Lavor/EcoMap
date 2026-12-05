import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/eco_icons.dart';

import '../../../core/map/geo.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/widgets/layout.dart';
import '../../../core/widgets/pill_field.dart';
import '../data/map_repository.dart';

/// Resultado da busca de endereço.
class AddressPick {
  const AddressPick(this.position, this.label, this.address);

  final GeoPoint position;
  final String label;
  final GeoAddress address;
}

/// "Buscar por endereço": autocomplete pelo backend (Places API).
Future<AddressPick?> showAddressSearch(
  BuildContext context, {
  GeoPoint? near,
}) => showModalBottomSheet<AddressPick>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => _AddressSearch(near: near),
);

class _AddressSearch extends ConsumerStatefulWidget {
  const _AddressSearch({this.near});

  final GeoPoint? near;

  @override
  ConsumerState<_AddressSearch> createState() => _AddressSearchState();
}

class _AddressSearchState extends ConsumerState<_AddressSearch> {
  final _session = List.generate(
    24,
    (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[Random.secure().nextInt(36)],
  ).join();
  Timer? _debounce;
  List<PlaceSuggestion> _results = const [];
  bool _loading = false;
  String? _message;
  int _requestId = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 3) {
      setState(() {
        _results = const [];
        _message = null;
      });
      return;
    }
    _debounce = Timer(
      const Duration(milliseconds: 400),
      () => _search(value.trim()),
    );
  }

  Future<void> _search(String query) async {
    final id = ++_requestId;
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final results = await ref
          .read(mapRepositoryProvider)
          .autocomplete(query, session: _session, near: widget.near);
      if (!mounted || id != _requestId) return;
      setState(() {
        _results = results;
        _message = results.isEmpty
            ? 'Nenhum endereço encontrado. Tente escrever de outro jeito.'
            : null;
      });
    } on ApiException catch (e) {
      if (mounted && id == _requestId) {
        setState(() {
          _results = const [];
          _message = e.userMessage;
        });
      }
    } finally {
      if (mounted && id == _requestId) setState(() => _loading = false);
    }
  }

  Future<void> _pick(PlaceSuggestion s) async {
    setState(() => _loading = true);
    try {
      final place = await ref
          .read(mapRepositoryProvider)
          .place(s.placeId, session: _session);
      if (!mounted) return;
      if (place.position == null) {
        setState(() => _message = 'Este endereço não tem localização no mapa.');
        return;
      }
      Navigator.of(
        context,
      ).pop(AddressPick(place.position!, s.mainText ?? s.description, place));
    } on ApiException catch (e) {
      if (mounted) setState(() => _message = e.userMessage);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: ContentWidth(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('Buscar por endereço', style: AppText.listTitle),
              const SizedBox(height: 12),
              SearchPill(
                autofocus: true,
                hint: 'Rua, número, bairro ou cidade',
                onChanged: _onChanged,
                onSubmitted: (v) {
                  if (v.trim().length >= 3) _search(v.trim());
                },
              ),
              const SizedBox(height: 8),
              if (_loading) const LinearProgressIndicator(minHeight: 3),
              if (_message != null)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(_message!, style: AppText.bodyText),
                ),
              Expanded(
                child: ListView.separated(
                  itemCount: _results.length,
                  separatorBuilder: (_, _) => const ThinDivider(),
                  itemBuilder: (context, i) {
                    final r = _results[i];
                    return ListTile(
                      minTileHeight: 56,
                      leading: const Icon(
                        PhosphorIconsRegular.mapPin,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        r.mainText ?? r.description,
                        style: AppText.label,
                      ),
                      subtitle: r.secondaryText == null
                          ? null
                          : Text(r.secondaryText!, style: AppText.muted),
                      onTap: _loading ? null : () => _pick(r),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
