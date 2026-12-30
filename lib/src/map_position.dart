import 'package:flutter/foundation.dart';

/// A place on the earth, in WGS 84 degrees.
///
/// ```dart
/// const MapPosition bridge = MapPosition(41.0451, 29.0343);
/// ```
@immutable
final class MapPosition {
  /// A position at [latitude] degrees north and [longitude] degrees east.
  const MapPosition(this.latitude, this.longitude)
    : assert(
        latitude >= -90 && latitude <= 90,
        'A latitude is between -90 and 90 degrees.',
      ),
      assert(
        longitude >= -180 && longitude <= 180,
        'A longitude is between -180 and 180 degrees.',
      );

  /// Degrees north of the equator, from -90 to 90.
  final double latitude;

  /// Degrees east of Greenwich, from -180 to 180.
  final double longitude;

  @override
  bool operator ==(Object other) =>
      other is MapPosition &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  @override
  String toString() => 'MapPosition($latitude, $longitude)';
}
