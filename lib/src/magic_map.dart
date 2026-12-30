import 'package:flutter/widgets.dart';
import 'package:magic/magic.dart' show WindTheme;

import 'camera/map_camera.dart';
import 'camera/web_mercator.dart';
import 'drivers/map_driver.dart';
import 'facades/magic_google_maps.dart';
import 'magic_map_controller.dart';
import 'map_mark.dart';
import 'map_position.dart';
import 'map_style.dart';
import 'map_view.dart';

/// A map with marks of your own.
///
/// It fills the space it is given, so that space has to be bounded. Which
/// driver draws it is up to `MagicGoogleMaps`: Google on a phone, a map drawn in
/// Flutter in a test.
///
/// ```dart
/// MagicMap(
///   position: const MapPosition(41.0082, 28.9784),
///   zoom: 13,
///   marks: marks,
///   onMarkTap: (id) => select(id),
///   padding: const EdgeInsets.only(bottom: 320),
/// )
/// ```
class MagicMap extends StatefulWidget {
  /// A map that starts at [position].
  const MagicMap({
    required this.position,
    this.zoom = 14,
    this.marks = const <MapMark>[],
    this.onMarkTap,
    this.onMapTap,
    this.onMoved,
    this.padding = EdgeInsets.zero,
    this.controller,
    this.style,
    this.brightness,
    this.interactive = true,
    this.rotates = false,
    this.tilts = false,
    this.claimsGestures = false,
    this.excludeFromSemantics = false,
    super.key,
  });

  /// The middle of the map at first. A later value does not move the map; a
  /// [controller] does.
  final MapPosition position;

  /// The zoom at first, in Google's steps from 2 to 21.
  final double zoom;

  /// The marks on the map. Each id occurs once.
  final List<MapMark> marks;

  /// Called with the id of the mark that was tapped. The camera stays where it
  /// is.
  final ValueChanged<String>? onMarkTap;

  /// Called with the place of a tap beside the marks.
  ///
  /// Google waits about a third of a second for a second tap before it reports
  /// one.
  final ValueChanged<MapPosition>? onMapTap;

  /// Called when the camera has come to rest somewhere else, or turned another
  /// way, moved by the person or by [controller]. Not called for the start.
  final ValueChanged<MapView>? onMoved;

  /// What covers the edges of the map in logical pixels, such as a sheet over
  /// its lower part. The camera's position is the middle of the rest, and stays
  /// there when the padding changes.
  final EdgeInsets padding;

  /// Moves the camera.
  final MagicMapController? controller;

  /// How the ground looks. Null takes [MapStyle.calm].
  final MapStyle? style;

  /// Whether the map is light or dark. Null follows the app: its `WindTheme`,
  /// or the system where there is none.
  final Brightness? brightness;

  /// Whether the person can move the map and tap on it. When false, a tap goes
  /// to what lies around the map, such as a card, and [controller] still moves
  /// it.
  final bool interactive;

  /// Whether two fingers can turn the map. The pretended map does not turn.
  final bool rotates;

  /// Whether two fingers can tilt the map. The pretended map does not tilt.
  final bool tilts;

  /// Whether a drag moves the map also where something around it scrolls.
  /// Without it, a list around the map takes the vertical drags.
  final bool claimsGestures;

  /// Hides the map and its marks from screen readers, for a page that has the
  /// same places in a list.
  final bool excludeFromSemantics;

  @override
  State<MagicMap> createState() => _MagicMapState();
}

class _MagicMapState extends State<MagicMap> {
  late final MapDriver _driver = MagicGoogleMaps.driver;
  late final MapCamera _start = MapCamera(
    widget.position,
    zoom: widget.zoom.clamp(MapCamera.minZoom, MapCamera.maxZoom),
  );

  late MapPosition _reportedPosition = _start.position;
  late double _reportedZoom = _start.zoom;
  late double _reportedBearing = _start.bearing;
  MapCameraPort? _port;

  @override
  void didUpdateWidget(MagicMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final MapCameraPort? port = _port;
    if (port == null || oldWidget.controller == widget.controller) return;

    oldWidget.controller?.detach(port);
    widget.controller?.attach(port);
  }

  @override
  void dispose() {
    final MapCameraPort? port = _port;
    if (port != null) widget.controller?.detach(port);
    super.dispose();
  }

  void _onReady(MapCameraPort port) {
    if (!mounted) return;

    _port = port;
    widget.controller?.attach(port);
  }

  /// Google also reports a rest without a move, for example after it drew the
  /// map for the first time, and answers with rounded numbers.
  void _onRest(MapView view) {
    if (!mounted) return;
    // A turn around the same place changes the bounds and nothing else in the
    // view. The bounds also change with the padding and the size, where nobody
    // moved the camera, so the direction is compared in their place.
    final double bearing = _port?.projection.camera.bearing ?? _start.bearing;
    final bool isSame =
        (view.position.latitude - _reportedPosition.latitude).abs() < 1e-6 &&
        (view.position.longitude - _reportedPosition.longitude).abs() < 1e-6 &&
        (view.zoom - _reportedZoom).abs() < 1e-3 &&
        WebMercator.degreesApart(bearing, _reportedBearing) < 0.1;
    if (isSame) return;

    _reportedPosition = view.position;
    _reportedZoom = view.zoom;
    _reportedBearing = bearing;
    widget.onMoved?.call(view);
  }

  bool get _hasUniqueIds =>
      widget.marks.map((MapMark mark) => mark.id).toSet().length ==
      widget.marks.length;

  @override
  Widget build(BuildContext context) {
    assert(_hasUniqueIds, 'Two marks of a MagicMap have the same id.');

    final MapScene scene = MapScene(
      start: _start,
      marks: widget.marks,
      padding: widget.padding,
      style: widget.style ?? _calm,
      brightness:
          widget.brightness ??
          WindTheme.maybeDataOf(context)?.brightness ??
          MediaQuery.platformBrightnessOf(context),
      interactive: widget.interactive,
      rotates: widget.rotates,
      tilts: widget.tilts,
      claimsGestures: widget.claimsGestures,
      onMarkTap: widget.interactive ? widget.onMarkTap : null,
      onMapTap: widget.interactive ? widget.onMapTap : null,
      onReady: _onReady,
      onRest: _onRest,
    );

    return ExcludeSemantics(
      excluding: widget.excludeFromSemantics,
      // One node around the marks, so that they are read together. Flutter
      // sorts nodes by place only below one that has a direction, and leaves
      // them in the order they were painted otherwise.
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        textDirection: Directionality.of(context),
        child: IgnorePointer(
          ignoring: !widget.interactive,
          child: _driver.build(context, scene),
        ),
      ),
    );
  }

  static final MapStyle _calm = MapStyle.calm();
}
