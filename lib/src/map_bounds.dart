import 'package:flutter/foundation.dart';

import 'map_position.dart';

/// The rectangle between two corners, in WGS 84 degrees.
///
/// Where it crosses the date line, the longitude of [southWest] is larger than
/// that of [northEast]. [contains] knows that; a query of your own has to.
@immutable
final class MapBounds {
  /// Bounds from the lower left corner to the upper right one, north up.
  const MapBounds({required this.southWest, required this.northEast});

  /// The corner with the smallest latitude, at the western side.
  final MapPosition southWest;

  /// The corner with the largest latitude, at the eastern side.
  final MapPosition northEast;

  /// Whether [position] lies inside, its edges included.
  bool contains(MapPosition position) {
    if (position.latitude < southWest.latitude ||
        position.latitude > northEast.latitude) {
      return false;
    }

    final bool eastOfWest = position.longitude >= southWest.longitude;
    final bool westOfEast = position.longitude <= northEast.longitude;

    return southWest.longitude <= northEast.longitude
        ? eastOfWest && westOfEast
        : eastOfWest || westOfEast;
  }

  @override
  bool operator ==(Object other) =>
      other is MapBounds &&
      other.southWest == southWest &&
      other.northEast == northEast;

  @override
  int get hashCode => Object.hash(southWest, northEast);

  @override
  String toString() => 'MapBounds($southWest, $northEast)';
}
