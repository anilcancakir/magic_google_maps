import 'package:flutter/foundation.dart';

import 'map_bounds.dart';
import 'map_position.dart';

/// What a map shows: the middle and the edges of the part its padding leaves
/// free.
@immutable
final class MapView {
  /// A view of [bounds] around [position].
  const MapView({
    required this.position,
    required this.zoom,
    required this.bounds,
  });

  /// The middle of the free part.
  final MapPosition position;

  /// The zoom in Google's steps: the world is 256 logical pixels wide at 0 and
  /// twice as wide with each step. About 14 shows a quarter of a city.
  final double zoom;

  /// The free part. On a turned map it is the upright rectangle around it; a
  /// tilt is not counted in.
  final MapBounds bounds;

  @override
  bool operator ==(Object other) =>
      other is MapView &&
      other.position == position &&
      other.zoom == zoom &&
      other.bounds == bounds;

  @override
  int get hashCode => Object.hash(position, zoom, bounds);

  @override
  String toString() => 'MapView($position, zoom: $zoom, $bounds)';
}
