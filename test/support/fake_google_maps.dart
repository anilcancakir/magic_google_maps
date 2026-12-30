import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart';

/// Stands in for Google's native map: it records what it is sent, in order, and
/// says what a test makes it say.
class FakeGoogleMaps extends GoogleMapsFlutterPlatform {
  /// What arrived, in order: `style`, `padding`, `markers`, `move`, `animate`.
  final List<String> log = <String>[];

  /// The cameras the map was sent to.
  final List<CameraPosition> cameras = <CameraPosition>[];

  /// The duration of the last animation.
  Duration? glide;

  /// What the map was created with.
  MapWidgetConfiguration? widget;

  /// The settings the map has now.
  MapConfiguration configuration = const MapConfiguration();

  /// The markers on the map now.
  Map<MarkerId, Marker> markers = <MarkerId, Marker>{};

  /// How many fingers reached the native map.
  int touches = 0;

  /// What Google says about the style.
  String? styleError;

  final StreamController<MapEvent<Object?>> _events =
      StreamController<MapEvent<Object?>>.broadcast(sync: true);
  int _mapId = 0;

  /// Moves the camera as a finger does and lets it rest.
  void drag(CameraPosition to) {
    _events
      ..add(CameraMoveEvent(_mapId, to))
      ..add(CameraIdleEvent(_mapId));
  }

  /// Reports a rest without a move.
  void rest() => _events.add(CameraIdleEvent(_mapId));

  /// Taps the marker [id].
  void tapMarker(String id) =>
      _events.add(MarkerTapEvent(_mapId, MarkerId(id)));

  /// Taps the map at [position].
  void tapMap(LatLng position) => _events.add(MapTapEvent(_mapId, position));

  Stream<T> _on<T>() =>
      _events.stream.where((MapEvent<Object?> event) => event is T).cast<T>();

  @override
  Future<void> init(int mapId) async => _mapId = mapId;

  @override
  Widget buildViewWithConfiguration(
    int creationId,
    PlatformViewCreatedCallback onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) {
    if (widget == null) {
      widget = widgetConfiguration;
      configuration = mapConfiguration;
      markers = <MarkerId, Marker>{
        for (final Marker marker in mapObjects.markers) marker.markerId: marker,
      };
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => onPlatformViewCreated(creationId),
      );
    }

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) => touches++,
      child: const SizedBox.expand(),
    );
  }

  @override
  Future<void> updateMapConfiguration(
    MapConfiguration update, {
    required int mapId,
  }) async {
    if (update.style != null) log.add('style');
    if (update.padding != null) log.add('padding');
    configuration = configuration.applyDiff(update);
  }

  @override
  Future<void> updateMarkers(
    MarkerUpdates updates, {
    required int mapId,
  }) async {
    if (updates.markersToAdd.isEmpty &&
        updates.markersToChange.isEmpty &&
        updates.markerIdsToRemove.isEmpty) {
      return;
    }
    log.add('markers');
    updates.markerIdsToRemove.forEach(markers.remove);
    for (final Marker marker in <Marker>[
      ...updates.markersToAdd,
      ...updates.markersToChange,
    ]) {
      markers[marker.markerId] = marker;
    }
  }

  @override
  Future<void> animateCameraWithConfiguration(
    CameraUpdate update,
    CameraUpdateAnimationConfiguration configuration, {
    required int mapId,
  }) async {
    log.add('animate');
    glide = configuration.duration;
    cameras.add((update as CameraUpdateNewCameraPosition).cameraPosition);
  }

  @override
  Future<void> moveCamera(CameraUpdate update, {required int mapId}) async {
    log.add('move');
    cameras.add((update as CameraUpdateNewCameraPosition).cameraPosition);
  }

  @override
  Future<String?> getStyleError({required int mapId}) async => styleError;

  @override
  Future<void> updatePolygons(PolygonUpdates _, {required int mapId}) async {}

  @override
  Future<void> updatePolylines(PolylineUpdates _, {required int mapId}) async {}

  @override
  Future<void> updateCircles(CircleUpdates _, {required int mapId}) async {}

  @override
  Future<void> updateHeatmaps(HeatmapUpdates _, {required int mapId}) async {}

  @override
  Future<void> updateTileOverlays({
    required Set<TileOverlay> newTileOverlays,
    required int mapId,
  }) async {}

  @override
  Future<void> updateClusterManagers(
    ClusterManagerUpdates _, {
    required int mapId,
  }) async {}

  @override
  Future<void> updateGroundOverlays(
    GroundOverlayUpdates _, {
    required int mapId,
  }) async {}

  @override
  Stream<CameraMoveStartedEvent> onCameraMoveStarted({required int mapId}) =>
      _on<CameraMoveStartedEvent>();

  @override
  Stream<CameraMoveEvent> onCameraMove({required int mapId}) =>
      _on<CameraMoveEvent>();

  @override
  Stream<CameraIdleEvent> onCameraIdle({required int mapId}) =>
      _on<CameraIdleEvent>();

  @override
  Stream<MarkerTapEvent> onMarkerTap({required int mapId}) =>
      _on<MarkerTapEvent>();

  @override
  Stream<MapTapEvent> onTap({required int mapId}) => _on<MapTapEvent>();

  @override
  Stream<InfoWindowTapEvent> onInfoWindowTap({required int mapId}) =>
      _on<InfoWindowTapEvent>();

  @override
  Stream<MarkerDragStartEvent> onMarkerDragStart({required int mapId}) =>
      _on<MarkerDragStartEvent>();

  @override
  Stream<MarkerDragEvent> onMarkerDrag({required int mapId}) =>
      _on<MarkerDragEvent>();

  @override
  Stream<MarkerDragEndEvent> onMarkerDragEnd({required int mapId}) =>
      _on<MarkerDragEndEvent>();

  @override
  Stream<PolylineTapEvent> onPolylineTap({required int mapId}) =>
      _on<PolylineTapEvent>();

  @override
  Stream<PolygonTapEvent> onPolygonTap({required int mapId}) =>
      _on<PolygonTapEvent>();

  @override
  Stream<CircleTapEvent> onCircleTap({required int mapId}) =>
      _on<CircleTapEvent>();

  @override
  Stream<MapLongPressEvent> onLongPress({required int mapId}) =>
      _on<MapLongPressEvent>();

  @override
  Stream<ClusterTapEvent> onClusterTap({required int mapId}) =>
      _on<ClusterTapEvent>();

  @override
  void dispose({required int mapId}) {}
}
