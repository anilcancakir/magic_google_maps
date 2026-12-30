import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../map_position.dart';
import 'web_mercator.dart';

/// Where a map looks: the position in the middle of the part its padding leaves
/// free, how close it is and which way is up.
@immutable
final class MapCamera {
  /// A camera over [position].
  const MapCamera(this.position, {required this.zoom, this.bearing = 0});

  /// The camera that shows all of [positions] as large as they fit into [size]
  /// without [padding], with [bearing] up.
  ///
  /// [maxZoom] keeps one position, or several close together, from being shown
  /// from right above. Positions on both sides of the date line are taken the
  /// short way round.
  ///
  /// Throws an [ArgumentError] when [positions] is empty.
  factory MapCamera.fitting(
    List<MapPosition> positions, {
    required Size size,
    EdgeInsets padding = EdgeInsets.zero,
    double maxZoom = MapCamera.maxZoom,
    double bearing = 0,
  }) {
    if (positions.isEmpty) {
      throw ArgumentError.value(positions, 'positions', 'must not be empty');
    }

    // 1. Lay the positions out side by side, starting after the widest empty
    //    stretch of the globe, and turn them the way the camera looks.
    final List<Offset> world = positions.map(WebMercator.project).toList();
    final double west = _westernmost(world);
    final double angle = -bearing * math.pi / 180;
    final List<Offset> turned = <Offset>[
      for (final Offset point in world)
        turn(point.dx < west ? point.translate(1, 0) : point, angle),
    ];

    // 2. The zoom at which the box around them fills the free part.
    Rect box = turned.first & Size.zero;
    for (final Offset point in turned) {
      box = box.expandToInclude(point & Size.zero);
    }
    final double width = math.max(size.width - padding.horizontal, 1);
    final double height = math.max(size.height - padding.vertical, 1);
    final double scale = math.min(width / box.width, height / box.height);
    final double zoom = scale.isFinite
        ? math.log(scale / worldSize) / math.ln2
        : maxZoom;

    return MapCamera(
      WebMercator.unproject(turn(box.center, -angle)),
      zoom: zoom.clamp(minZoom, math.max(minZoom, maxZoom)),
      bearing: bearing,
    );
  }

  /// How wide the world is at zoom 0, in logical pixels.
  static const double worldSize = 256;

  /// The smallest zoom a map of this package goes to.
  static const double minZoom = 2;

  /// The largest zoom a map of this package goes to.
  static const double maxZoom = 21;

  /// The middle of the free part of the map.
  final MapPosition position;

  /// The zoom in Google's steps, see `MapView.zoom`.
  final double zoom;

  /// The direction that is up, in degrees clockwise from north.
  final double bearing;

  /// This camera with some values replaced.
  MapCamera copyWith({MapPosition? position, double? zoom, double? bearing}) =>
      MapCamera(
        position ?? this.position,
        zoom: zoom ?? this.zoom,
        bearing: bearing ?? this.bearing,
      );

  /// [point] turned around the origin by [angle] radians, clockwise on a
  /// screen.
  static Offset turn(Offset point, double angle) {
    if (angle == 0) return point;
    final double cos = math.cos(angle);
    final double sin = math.sin(angle);

    return Offset(
      point.dx * cos - point.dy * sin,
      point.dx * sin + point.dy * cos,
    );
  }

  /// The horizontal place after the widest stretch without a point.
  static double _westernmost(List<Offset> world) {
    final List<double> xs = world.map((Offset point) => point.dx).toList()
      ..sort();
    double west = xs.first;
    double widest = xs.first + 1 - xs.last;
    for (int index = 1; index < xs.length; index++) {
      final double stretch = xs[index] - xs[index - 1];
      if (stretch > widest) {
        widest = stretch;
        west = xs[index];
      }
    }

    return west;
  }

  @override
  bool operator ==(Object other) =>
      other is MapCamera &&
      other.position == position &&
      other.zoom == zoom &&
      other.bearing == bearing;

  @override
  int get hashCode => Object.hash(position, zoom, bearing);

  @override
  String toString() => 'MapCamera($position, zoom: $zoom, bearing: $bearing)';
}
