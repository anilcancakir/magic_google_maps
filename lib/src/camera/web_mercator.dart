import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../map_position.dart';

/// The projection Google draws with, on a world that is 1 wide and 1 high with
/// its origin in the north-west corner.
abstract final class WebMercator {
  /// The latitude at which the square world ends, in degrees.
  static const double maxLatitude = 85.05112877980659;

  /// Where [position] lies in the unit world. A latitude past [maxLatitude]
  /// lies on the edge.
  static Offset project(MapPosition position) {
    final double latitude =
        position.latitude.clamp(-maxLatitude, maxLatitude) * math.pi / 180;

    return Offset(
      position.longitude / 360 + 0.5,
      0.5 - math.log(math.tan(math.pi / 4 + latitude / 2)) / (2 * math.pi),
    );
  }

  /// The position at [point] of the unit world. Going past the date line comes
  /// out at the other side, going past a pole stops there.
  static MapPosition unproject(Offset point) {
    final double y = point.dy.clamp(0.0, 1.0);
    final double latitude =
        (2 * math.atan(math.exp((0.5 - y) * 2 * math.pi)) - math.pi / 2) *
        180 /
        math.pi;
    final double x = point.dx - point.dx.floorToDouble();

    return MapPosition(
      latitude.clamp(-90.0, 90.0),
      (x * 360 - 180).clamp(-180.0, 180.0),
    );
  }

  /// [distance] between two horizontal places, taken the short way round.
  static double shortWay(double distance) =>
      distance - (distance + 0.5).floorToDouble();

  /// How far two angles in degrees lie apart, the short way round: 359 and 1
  /// are 2 apart.
  static double degreesApart(double a, double b) =>
      shortWay((a - b) / 360).abs() * 360;
}
