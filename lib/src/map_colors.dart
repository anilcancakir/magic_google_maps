import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

/// The few colours a calm map is made of. Alpha is ignored: Google's style
/// takes opaque colours only.
@immutable
final class MapColors {
  /// The five colours of one brightness.
  const MapColors({
    required this.ground,
    required this.water,
    required this.road,
    required this.label,
    required this.park,
  });

  /// The land, and the outline of the labels.
  final Color ground;

  /// Seas, lakes and rivers.
  final Color water;

  /// Roads of every kind.
  final Color road;

  /// The text of the labels, and the borders.
  final Color label;

  /// Parks.
  final Color park;

  /// The colours a light map takes when the app names none.
  static const MapColors light = MapColors(
    ground: Color(0xFFF2F3F5),
    water: Color(0xFFC3DAEE),
    road: Color(0xFFFFFFFF),
    label: Color(0xFF5B6472),
    park: Color(0xFFD8EAD3),
  );

  /// The colours a dark map takes when the app names none.
  static const MapColors dark = MapColors(
    ground: Color(0xFF181B20),
    water: Color(0xFF10263A),
    road: Color(0xFF2F353F),
    label: Color(0xFF98A2B1),
    park: Color(0xFF1B2C20),
  );

  @override
  bool operator ==(Object other) =>
      other is MapColors &&
      other.ground == ground &&
      other.water == water &&
      other.road == road &&
      other.label == label &&
      other.park == park;

  @override
  int get hashCode => Object.hash(ground, water, road, label, park);
}
