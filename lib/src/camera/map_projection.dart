import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../map_bounds.dart';
import '../map_position.dart';
import '../map_view.dart';
import 'map_camera.dart';
import 'web_mercator.dart';

/// Turns positions into places on the screen and back, for one [camera] over a
/// map of one [size].
///
/// It is Web Mercator with Google's zoom steps, so it agrees with a Google map
/// that is not tilted.
@immutable
final class MapProjection {
  /// The projection of a map of [size] logical pixels that is covered by
  /// [padding].
  const MapProjection({
    required this.camera,
    required this.size,
    this.padding = EdgeInsets.zero,
  });

  /// Where the map looks.
  final MapCamera camera;

  /// The size of the whole map in logical pixels.
  final Size size;

  /// What covers the edges of the map in logical pixels.
  final EdgeInsets padding;

  /// The part of the map that [padding] leaves free.
  Rect get free => padding.deflateRect(Offset.zero & size);

  double get _angle => -camera.bearing * math.pi / 180;

  static double _scaleAt(double zoom) =>
      MapCamera.worldSize * math.pow(2, zoom);

  /// Where [position] lies on the map, from its upper left corner. Of the
  /// copies of the world, the one nearest to the camera counts.
  Offset toScreen(MapPosition position) {
    final Offset distance =
        WebMercator.project(position) - WebMercator.project(camera.position);
    final Offset near = Offset(WebMercator.shortWay(distance.dx), distance.dy);

    return free.center + MapCamera.turn(near * _scaleAt(camera.zoom), _angle);
  }

  /// The position under [point], counted from the map's upper left corner.
  MapPosition toPosition(Offset point) => WebMercator.unproject(worldAt(point));

  /// Where [point] lies in a world that is 1 wide, without going back to the
  /// other side past the date line.
  Offset worldAt(Offset point) =>
      WebMercator.project(camera.position) +
      MapCamera.turn(point - free.center, -_angle) / _scaleAt(camera.zoom);

  /// The camera that has [position] under [point], at [zoom] or as close as
  /// now. This is what a finger that drags and pinches asks for.
  MapCamera cameraHolding(MapPosition position, Offset point, {double? zoom}) {
    final double next = (zoom ?? camera.zoom).clamp(
      MapCamera.minZoom,
      MapCamera.maxZoom,
    );
    final Offset middle =
        WebMercator.project(position) -
        MapCamera.turn(point - free.center, -_angle) / _scaleAt(next);

    return camera.copyWith(position: WebMercator.unproject(middle), zoom: next);
  }

  /// What the free part shows.
  MapView get view {
    final List<Offset> corners = <Offset>[
      worldAt(free.topLeft),
      worldAt(free.topRight),
      worldAt(free.bottomLeft),
      worldAt(free.bottomRight),
    ];
    double most(Iterable<double> values, double Function(double, double) of) =>
        values.reduce(of);
    final Iterable<double> xs = corners.map((Offset corner) => corner.dx);
    final Iterable<double> ys = corners.map((Offset corner) => corner.dy);
    final double west = most(xs, math.min);
    final double east = most(xs, math.max);
    final MapPosition southWest = WebMercator.unproject(
      Offset(west, most(ys, math.max)),
    );
    final MapPosition northEast = WebMercator.unproject(
      Offset(east, most(ys, math.min)),
    );
    final bool isWholeWorld = east - west >= 1;

    return MapView(
      position: camera.position,
      zoom: camera.zoom,
      bounds: MapBounds(
        southWest: isWholeWorld
            ? MapPosition(southWest.latitude, -180)
            : southWest,
        northEast: isWholeWorld
            ? MapPosition(northEast.latitude, 180)
            : northEast,
      ),
    );
  }
}
