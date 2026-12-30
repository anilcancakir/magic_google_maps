import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart' show kThemeAnimationDuration;

import '../camera/map_camera.dart';
import '../camera/map_projection.dart';
import '../camera/web_mercator.dart';
import '../map_mark.dart';
import '../map_position.dart';
import '../marks/mark_easel.dart';
import '../marks/mark_figure.dart';
import '../marks/mark_look.dart';
import '../marks/mark_pictures.dart';
import '../marks/mark_semantics.dart';
import 'map_driver.dart';

/// Draws with Google Maps, on Android and iOS.
///
/// The key belongs to the native halves of the app. Without one the app ends
/// when the first map opens, with a wrong one the map stays grey, and Dart sees
/// neither: `dart run magic:dowel maps:doctor` looks for it.
///
/// Google's own buttons (toolbar, zoom, compass, my location) are off.
final class GoogleMapDriver implements MapDriver {
  /// Google's map.
  const GoogleMapDriver();

  @override
  Widget build(BuildContext context, MapScene scene) =>
      _GoogleMapView(scene: scene);
}

class _GoogleMapView extends StatefulWidget {
  const _GoogleMapView({required this.scene});

  final MapScene scene;

  @override
  State<_GoogleMapView> createState() => _GoogleMapViewState();
}

class _GoogleMapViewState extends State<_GoogleMapView>
    implements MapCameraPort {
  static const Duration _glide = Duration(milliseconds: 300);

  final MarkPictures<BitmapDescriptor> _pictures =
      MarkPictures<BitmapDescriptor>();

  /// What each mark wears, so that it stays on the map while a new look is
  /// drawn.
  final Map<String, BitmapDescriptor> _worn = <String, BitmapDescriptor>{};

  GoogleMapController? _google;
  late MapCamera _camera = widget.scene.start;
  MapCamera? _goal;

  /// Whether a finger was on the map since it was last sent to a [_goal].
  bool _isTouched = false;

  /// Runs while the theme of the app may still be changing.
  Timer? _themeChange;

  double _tilt = 0;
  Size _size = Size.zero;

  String? get _json => widget.scene.style.jsonFor(widget.scene.brightness);

  @override
  MapProjection get projection => _projectionOf(_goal ?? _camera);

  MapProjection _projectionOf(MapCamera camera) =>
      MapProjection(camera: camera, size: _size, padding: widget.scene.padding);

  @override
  void didUpdateWidget(_GoogleMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final MapScene before = oldWidget.scene;
    if (before.padding != widget.scene.padding) _keepCamera();
    if (before.style.jsonFor(before.brightness) != _json) {
      _afterUpdate(() => unawaited(_reportStyleError()));
    }
    if (before.brightness != widget.scene.brightness) _awaitTheme();
  }

  @override
  void dispose() {
    _themeChange?.cancel();
    super.dispose();
  }

  /// A new brightness comes with a theme that takes a while to change. Each
  /// repaint of an easel starts the wait again, so that it outlasts a theme
  /// that takes longer than usual.
  void _awaitTheme() {
    _themeChange?.cancel();
    _themeChange = Timer(
      kThemeAnimationDuration,
      () => setState(() => _themeChange = null),
    );
  }

  /// Holds the position in the middle of the new free part: what the SDK does
  /// with its camera when the padding changes is its own affair.
  void _keepCamera() {
    final MapCamera? goal = _goal;
    final MapCamera camera = goal ?? _camera;
    _afterUpdate(() => move(camera, animated: goal != null));
  }

  /// Runs [action] once [GoogleMap] has sent its new configuration, which it
  /// does in a microtask after the build.
  void _afterUpdate(VoidCallback action) {
    if (_google == null) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      scheduleMicrotask(() {
        if (mounted) action();
      });
    });
  }

  void _onMapCreated(GoogleMapController google) {
    _google = google;
    if (widget.scene.padding != EdgeInsets.zero) {
      move(_camera, animated: false);
    }
    unawaited(_reportStyleError());
    widget.scene.onReady(this);
  }

  Future<void> _reportStyleError() async {
    final String? error = await _google!.getStyleError();
    if (error == null) return;

    FlutterError.reportError(
      FlutterErrorDetails(
        exception: FormatException(
          'Google refused the style of the map: $error',
        ),
        library: 'magic_google_maps',
        context: ErrorDescription('while styling a map'),
      ),
    );
  }

  @override
  void move(MapCamera camera, {required bool animated}) {
    final GoogleMapController google = _google!;
    final CameraUpdate update = CameraUpdate.newCameraPosition(
      CameraPosition(
        target: LatLng(camera.position.latitude, camera.position.longitude),
        zoom: camera.zoom,
        bearing: camera.bearing,
        tilt: _tilt,
      ),
    );

    _goal = camera;
    _isTouched = false;
    unawaited(
      animated && !MediaQuery.disableAnimationsOf(context)
          ? google.animateCamera(update, duration: _glide)
          : google.moveCamera(update),
    );
  }

  void _onCameraMove(CameraPosition position) {
    _tilt = position.tilt;
    _camera = MapCamera(
      MapPosition(position.target.latitude, position.target.longitude),
      zoom: position.zoom,
      bearing: position.bearing,
    );
  }

  void _onCameraIdle() {
    if (!mounted) return;

    // The marks' semantics follow the camera when it rests. A rest may still
    // be on its way from before the last move: the goal stays until the camera
    // is there, or a finger took the map from it.
    final MapCamera? goal = _goal;
    setState(() {
      if (goal != null && (_isTouched || _hasReached(goal))) _goal = null;
    });
    widget.scene.onRest(_projectionOf(_camera).view);
  }

  /// Whether the camera is where [goal] is, give or take what the SDK rounds.
  bool _hasReached(MapCamera goal) =>
      (_camera.position.latitude - goal.position.latitude).abs() < 1e-5 &&
      WebMercator.degreesApart(
            _camera.position.longitude,
            goal.position.longitude,
          ) <
          1e-5 &&
      (_camera.zoom - goal.zoom).abs() < 1e-2 &&
      WebMercator.degreesApart(_camera.bearing, goal.bearing) < 0.1;

  void _onFinger(PointerEvent _) => _isTouched = true;

  void _onDrawn(MarkLook look, Uint8List png, {required bool isLast}) {
    setState(
      () => _pictures.store(
        look,
        BitmapDescriptor.bytes(
          png,
          width: look.size.width,
          height: look.size.height,
        ),
        isLast: isLast,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      _size = constraints.biggest;
      final MapScene scene = widget.scene;
      final double ratio = MediaQuery.devicePixelRatioOf(context);

      // 1. What each mark should look like, and which looks were never drawn.
      final Map<MarkLook, MarkFigure> undrawn = <MarkLook, MarkFigure>{};
      final Set<MarkLook> looks = <MarkLook>{};
      final Set<Marker> markers = <Marker>{};
      final List<Widget> semantics = <Widget>[];
      final MapProjection resting = _projectionOf(_camera);
      for (final MapMark mark in scene.marks) {
        final MarkFigure figure = MarkFigure.of(context, mark);
        final MarkLook look = MarkLook(
          figure,
          brightness: scene.brightness,
          ratio: ratio,
        );
        looks.add(look);
        if (!_pictures.isFinished(look)) undrawn[look] ??= figure;

        // 2. A mark is on the map as soon as it has any picture.
        final BitmapDescriptor? icon = _pictures[look] ?? _worn[mark.id];
        if (icon != null) {
          _worn[mark.id] = icon;
          markers.add(_marker(figure, icon));
        }
        semantics.add(_semantics(figure, resting));
      }
      _worn.removeWhere(
        (String id, _) => !scene.marks.any((MapMark mark) => mark.id == id),
      );
      _pictures.trim(looks);

      return ClipRect(
        child: Stack(
          children: <Widget>[
            for (final MapEntry<MarkLook, MarkFigure> entry in undrawn.entries)
              _easel(entry.key, entry.value),
            Positioned.fill(
              child: ExcludeSemantics(
                child: Listener(
                  onPointerDown: _onFinger,
                  onPointerMove: _onFinger,
                  child: _map(markers),
                ),
              ),
            ),
            ...semantics,
          ],
        ),
      );
    },
  );

  Widget _map(Set<Marker> markers) {
    final MapScene scene = widget.scene;
    final ValueChanged<MapPosition>? onMapTap = scene.onMapTap;

    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: LatLng(
          scene.start.position.latitude,
          scene.start.position.longitude,
        ),
        zoom: scene.start.zoom,
      ),
      style: _json,
      padding: scene.padding,
      markers: markers,
      minMaxZoomPreference: const MinMaxZoomPreference(
        MapCamera.minZoom,
        MapCamera.maxZoom,
      ),
      mapToolbarEnabled: false,
      zoomControlsEnabled: false,
      compassEnabled: false,
      myLocationButtonEnabled: false,
      scrollGesturesEnabled: scene.interactive,
      zoomGesturesEnabled: scene.interactive,
      rotateGesturesEnabled: scene.interactive && scene.rotates,
      tiltGesturesEnabled: scene.interactive && scene.tilts,
      gestureRecognizers: scene.interactive && scene.claimsGestures
          ? <Factory<OneSequenceGestureRecognizer>>{
              const Factory<OneSequenceGestureRecognizer>(
                EagerGestureRecognizer.new,
              ),
            }
          : const <Factory<OneSequenceGestureRecognizer>>{},
      onMapCreated: _onMapCreated,
      onCameraMove: _onCameraMove,
      onCameraIdle: _onCameraIdle,
      onTap: onMapTap == null
          ? null
          : (LatLng at) => onMapTap(MapPosition(at.latitude, at.longitude)),
    );
  }

  Marker _marker(MarkFigure figure, BitmapDescriptor icon) {
    final MapMark mark = figure.mark;
    final Offset anchor = figure.anchor.alongSize(const Size(1, 1));

    return Marker(
      markerId: MarkerId(mark.id),
      position: LatLng(mark.position.latitude, mark.position.longitude),
      icon: icon,
      anchor: anchor,
      zIndexInt: mark.selected ? 1 : 0,
      // Without it Google moves the camera to the mark.
      consumeTapEvents: true,
      onTap: () => widget.scene.onMarkTap?.call(mark.id),
    );
  }

  /// Google's markers say nothing to a screen reader through Flutter, so each
  /// one has a box of its own above the map. Touches go through it.
  Widget _semantics(MarkFigure figure, MapProjection resting) {
    final MapMark mark = figure.mark;
    final ValueChanged<String>? onMarkTap = widget.scene.onMarkTap;

    return Positioned.fromRect(
      key: ValueKey<String>('magic_google_maps.semantics.${mark.id}'),
      rect: MarkSemantics.reachable(
        figure.boxAt(resting.toScreen(mark.position)),
        _size,
      ),
      child: MarkSemantics(
        label: mark.label,
        selected: mark.selected,
        onTap: onMarkTap == null ? null : () => onMarkTap(mark.id),
      ),
    );
  }

  /// Laid out beside the map, where [ClipRect] keeps it from being seen before
  /// the platform view covers the space.
  Widget _easel(MarkLook look, MarkFigure figure) => Positioned(
    key: ValueKey<MarkLook>(look),
    left: _size.width + 1,
    top: 0,
    width: look.size.width,
    height: look.size.height,
    child: TickerMode(
      enabled: false,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: MarkEasel(
            figure: figure,
            ratio: look.ratio,
            isThemeChanging: _themeChange != null,
            onRepaint: _awaitTheme,
            onDrawn: (Uint8List png, {required bool isLast}) =>
                _onDrawn(look, png, isLast: isLast),
          ),
        ),
      ),
    ),
  );
}
