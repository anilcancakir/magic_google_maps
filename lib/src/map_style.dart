import 'dart:convert';
import 'dart:ui' show Brightness, Color;

import 'package:flutter/foundation.dart';

import 'map_colors.dart';

/// How the ground of a map looks, for a light and a dark app.
///
/// [MapStyle.calm] builds it from a few colours. The plain constructor takes
/// JSON of your own, in the format of Google's
/// [style reference](https://developers.google.com/maps/documentation/android-sdk/style-reference).
///
/// ```dart
/// final MapStyle style = MapStyle.calm(hidesShops: true, hidesTransit: true);
/// ```
@immutable
final class MapStyle {
  /// Google's style JSON for each brightness; null draws Google's own look,
  /// which is a light one.
  ///
  /// JSON that Google refuses leaves the look as it was and is reported through
  /// `FlutterError.reportError`. The pretended map cannot read JSON: it takes
  /// [MapColors.light] and [MapColors.dark].
  const MapStyle({this.light, this.dark})
    : _lightColors = MapColors.light,
      _darkColors = MapColors.dark;

  const MapStyle._({
    required this.light,
    required this.dark,
    required this._lightColors,
    required this._darkColors,
  });

  /// A quiet map in the colours of [light] and [dark].
  ///
  /// [hidesShops] takes shops, restaurants and other businesses off the map, so
  /// that they do not compete with your marks; [hidesTransit] takes stations
  /// and lines off.
  factory MapStyle.calm({
    MapColors light = MapColors.light,
    MapColors dark = MapColors.dark,
    bool hidesShops = false,
    bool hidesTransit = false,
  }) {
    String build(MapColors colors) =>
        _calmJson(colors, hidesShops: hidesShops, hidesTransit: hidesTransit);

    return MapStyle._(
      light: build(light),
      dark: build(dark),
      lightColors: light,
      darkColors: dark,
    );
  }

  /// Google's style JSON while the app is light, or null for Google's own look.
  final String? light;

  /// Google's style JSON while the app is dark, or null for Google's own look.
  final String? dark;

  final MapColors _lightColors;
  final MapColors _darkColors;

  /// The JSON for [brightness].
  String? jsonFor(Brightness brightness) => switch (brightness) {
    Brightness.light => light,
    Brightness.dark => dark,
  };

  /// The colours for [brightness], for a driver that draws the ground itself.
  MapColors colorsFor(Brightness brightness) => switch (brightness) {
    Brightness.light => _lightColors,
    Brightness.dark => _darkColors,
  };

  static String _calmJson(
    MapColors colors, {
    required bool hidesShops,
    required bool hidesTransit,
  }) {
    Map<String, Object> paint(Color color, String element, [String? feature]) =>
        <String, Object>{
          'featureType': ?feature,
          'elementType': element,
          'stylers': <Object>[
            <String, String>{'color': _hex(color)},
          ],
        };
    Map<String, Object> hide(String feature, [String? element]) =>
        <String, Object>{
          'featureType': feature,
          'elementType': ?element,
          'stylers': <Object>[
            <String, String>{'visibility': 'off'},
          ],
        };

    // A later rule wins over an earlier one, so the general ones come first.
    return jsonEncode(<Object>[
      paint(colors.ground, 'geometry'),
      paint(colors.label, 'labels.text.fill'),
      paint(colors.ground, 'labels.text.stroke'),
      paint(colors.label, 'geometry.stroke', 'administrative'),
      hide('administrative.land_parcel'),
      paint(colors.park, 'geometry', 'poi.park'),
      paint(colors.road, 'geometry', 'road'),
      hide('road', 'labels.icon'),
      paint(colors.water, 'geometry', 'water'),
      if (hidesShops) hide('poi.business'),
      if (hidesTransit) hide('transit'),
    ]);
  }

  static String _hex(Color color) {
    final int rgb = color.toARGB32() & 0xFFFFFF;

    return '#${rgb.toRadixString(16).padLeft(6, '0')}';
  }

  @override
  bool operator ==(Object other) =>
      other is MapStyle &&
      other.light == light &&
      other.dark == dark &&
      other._lightColors == _lightColors &&
      other._darkColors == _darkColors;

  @override
  int get hashCode => Object.hash(light, dark, _lightColors, _darkColors);
}
