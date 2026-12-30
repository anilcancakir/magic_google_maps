import 'package:flutter/widgets.dart';

import 'camera/map_camera.dart';
import 'drivers/map_driver.dart';
import 'map_position.dart';
import 'map_view.dart';

/// Moves the camera of one `MagicMap`.
///
/// It can be used before the map is on the screen: the last move asked for is
/// made as soon as the map can move. After the map is gone it waits for the
/// next one. It holds nothing that has to be disposed.
///
/// ```dart
/// final MagicMapController controller = MagicMapController();
///
/// controller.moveTo(place, zoom: 16);
/// controller.fit(<MapPosition>[here, place]);
/// ```
class MagicMapController {
  MapCameraPort? _port;
  void Function(MapCameraPort port)? _waiting;

  /// What the map shows, or null while no map can move. During an animation it
  /// is the view the animation ends in.
  MapView? get view => _port?.projection.view;

  /// Puts [position] in the middle of the part of the map its padding leaves
  /// free, at [zoom] or as close as now.
  ///
  /// The camera glides there unless [animated] is false or the system asks for
  /// less motion. `MagicMap.onMoved` says when it has arrived.
  void moveTo(MapPosition position, {double? zoom, bool animated = true}) {
    _move(
      (MapCameraPort port) => port.move(
        port.projection.camera.copyWith(
          position: position,
          zoom: zoom?.clamp(MapCamera.minZoom, MapCamera.maxZoom),
        ),
        animated: animated,
      ),
    );
  }

  /// Shows all of [positions] as large as they fit into the part of the map its
  /// padding leaves free, [margin] logical pixels away from its edges so that
  /// the pictures of the marks fit too.
  ///
  /// [maxZoom] is as close as it goes for one position or several near each
  /// other. An empty list leaves the camera where it is.
  void fit(
    List<MapPosition> positions, {
    EdgeInsets margin = const EdgeInsets.all(32),
    double maxZoom = 16,
    bool animated = true,
  }) {
    if (positions.isEmpty) return;

    _move(
      (MapCameraPort port) => port.move(
        MapCamera.fitting(
          positions,
          size: port.projection.size,
          padding: port.projection.padding + margin,
          maxZoom: maxZoom,
          bearing: port.projection.camera.bearing,
        ),
        animated: animated,
      ),
    );
  }

  /// Hands the camera of a map that is ready to this controller. `MagicMap`
  /// calls it; a controller moves one map at a time.
  void attach(MapCameraPort port) {
    assert(
      _port == null,
      'A MagicMapController belongs to one MagicMap at a time.',
    );
    _port = port;

    final void Function(MapCameraPort port)? waiting = _waiting;
    _waiting = null;
    waiting?.call(port);
  }

  /// Takes [port] back when its map leaves the screen. `MagicMap` calls it.
  void detach(MapCameraPort port) {
    if (identical(_port, port)) _port = null;
  }

  void _move(void Function(MapCameraPort port) move) {
    final MapCameraPort? port = _port;
    if (port == null) {
      _waiting = move;
      return;
    }

    move(port);
  }
}
