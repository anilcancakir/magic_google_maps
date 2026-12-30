import 'package:flutter/widgets.dart';

import '../camera/map_camera.dart';
import '../camera/map_projection.dart';
import '../map_mark.dart';
import '../map_position.dart';
import '../map_style.dart';
import '../map_view.dart';

/// Draws maps for `MagicMap`: Google's, or the pretended one.
///
/// Bind one of your own as `magic_google_maps` in the container to draw with something
/// else.
abstract interface class MapDriver {
  /// The map of [scene], filling the space it is given.
  ///
  /// It is called again with a new scene whenever something changes, and has to
  /// keep the camera then: [MapScene.start] counts for the first one only.
  ///
  /// A driver answers for the marks' semantics too: each mark is reachable by a
  /// screen reader through its label.
  Widget build(BuildContext context, MapScene scene);
}

/// Everything a [MapDriver] has to draw and to report back.
@immutable
final class MapScene {
  /// The scene `MagicMap` hands to its driver.
  const MapScene({
    required this.start,
    required this.marks,
    required this.padding,
    required this.style,
    required this.brightness,
    required this.interactive,
    required this.rotates,
    required this.tilts,
    required this.claimsGestures,
    required this.onMarkTap,
    required this.onMapTap,
    required this.onReady,
    required this.onRest,
  });

  /// Where the camera stands at first.
  final MapCamera start;

  /// The marks, each with an id of its own.
  final List<MapMark> marks;

  /// What covers the edges of the map in logical pixels. When it changes, the
  /// camera keeps its position, in the middle of the new free part.
  final EdgeInsets padding;

  /// How the ground looks.
  final MapStyle style;

  /// Which half of [style] counts, and what the pictures of the marks are
  /// drawn for.
  final Brightness brightness;

  /// Whether the person can move the map at all. Taps do not arrive either
  /// when it is false: `MagicMap` keeps them away.
  final bool interactive;

  /// Whether two fingers can turn the map.
  final bool rotates;

  /// Whether two fingers can tilt the map.
  final bool tilts;

  /// Whether a drag belongs to the map also where something around it scrolls.
  final bool claimsGestures;

  /// Called with the id of a tapped mark. Null when nobody listens.
  final ValueChanged<String>? onMarkTap;

  /// Called with the place of a tap beside the marks. Null when nobody
  /// listens.
  final ValueChanged<MapPosition>? onMapTap;

  /// Called once, when the map has a size and its camera can be moved.
  final ValueChanged<MapCameraPort> onReady;

  /// Called whenever the camera has come to rest, never while the call that
  /// moved it still runs.
  final ValueChanged<MapView> onRest;

  /// This scene with other ways back, for a driver that stands around another
  /// one.
  MapScene reportingTo({required ValueChanged<MapCameraPort> onReady}) =>
      MapScene(
        start: start,
        marks: marks,
        padding: padding,
        style: style,
        brightness: brightness,
        interactive: interactive,
        rotates: rotates,
        tilts: tilts,
        claimsGestures: claimsGestures,
        onMarkTap: onMarkTap,
        onMapTap: onMapTap,
        onReady: onReady,
        onRest: onRest,
      );
}

/// The camera of a map that is on the screen.
abstract interface class MapCameraPort {
  /// The map's projection now. While an animation runs it is the one the
  /// animation ends in.
  MapProjection get projection;

  /// Moves the camera, gliding when [animated]. A move that is still running
  /// is given up for this one.
  void move(MapCamera camera, {required bool animated});
}
