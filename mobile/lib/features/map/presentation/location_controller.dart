import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/location_service.dart';
import '../../../core/map/geo.dart';

/// Estado do centro do mapa: localização do aparelho ou endereço buscado.
class MapLocationState {
  const MapLocationState({
    this.loading = false,
    this.status,
    this.device,
    this.manual,
    this.manualLabel,
  });

  final bool loading;
  final LocationStatus? status;

  /// Posição do aparelho (só em memória, nunca enviada além da consulta).
  final GeoPoint? device;

  /// Centro escolhido por "Buscar por endereço".
  final GeoPoint? manual;
  final String? manualLabel;

  GeoPoint? get center => manual ?? device;

  bool get denied =>
      !loading &&
      center == null &&
      status != null &&
      status != LocationStatus.granted;
}

class MapLocationController extends Notifier<MapLocationState> {
  bool _requested = false;

  @override
  MapLocationState build() => const MapLocationState();

  /// Pede a localização só quando o mapa é aberto.
  Future<void> ensure() async {
    if (_requested) return;
    _requested = true;
    await refresh();
  }

  Future<void> refresh() async {
    state = MapLocationState(
      loading: true,
      manual: state.manual,
      manualLabel: state.manualLabel,
      device: state.device,
    );
    final result = await ref.read(locationServiceProvider).current();
    state = MapLocationState(
      status: result.status,
      device: result.position ?? state.device,
      manual: state.manual,
      manualLabel: state.manualLabel,
    );
  }

  /// "PERMITIR LOCALIZAÇÃO": pede de novo ou abre as configurações.
  Future<void> allow() async {
    if (state.status == LocationStatus.deniedForever ||
        state.status == LocationStatus.serviceDisabled) {
      await ref.read(locationServiceProvider).openSettings();
    }
    await refresh();
  }

  void setManual(GeoPoint point, String label) {
    state = MapLocationState(
      status: state.status,
      device: state.device,
      manual: point,
      manualLabel: label,
    );
  }

  void clearManual() {
    state = MapLocationState(status: state.status, device: state.device);
  }
}

final mapLocationProvider =
    NotifierProvider<MapLocationController, MapLocationState>(
      MapLocationController.new,
    );
