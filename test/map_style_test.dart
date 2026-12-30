import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

const MapColors _light = MapColors(
  ground: Color(0xFFF1F2F4),
  water: Color(0xFFBFD8EE),
  road: Color(0xFFFFFFFF),
  label: Color(0xFF55606E),
  park: Color(0xFFD6EAD2),
);
const MapColors _dark = MapColors(
  ground: Color(0xFF15181D),
  water: Color(0xFF0E2233),
  road: Color(0xFF2B313A),
  label: Color(0xFF9AA5B4),
  park: Color(0xFF17281C),
);

List<Map<String, dynamic>> _rules(String? json) =>
    (jsonDecode(json!) as List<dynamic>).cast<Map<String, dynamic>>();

Map<String, dynamic>? _rule(String? json, String feature, [String? element]) =>
    _rules(json)
        .where(
          (Map<String, dynamic> rule) =>
              rule['featureType'] == feature &&
              (element == null || rule['elementType'] == element),
        )
        .firstOrNull;

void main() {
  test('a style of its own is handed over as it is, per brightness', () {
    const MapStyle style = MapStyle(light: '[]', dark: '[{}]');

    expect(style.jsonFor(Brightness.light), '[]');
    expect(style.jsonFor(Brightness.dark), '[{}]');
    expect(const MapStyle().jsonFor(Brightness.dark), isNull);
  });

  test('the calm style colours each part for each brightness', () {
    final MapStyle style = MapStyle.calm(light: _light, dark: _dark);

    for (final (Brightness brightness, String water, String park)
        in <(Brightness, String, String)>[
          (Brightness.light, '#bfd8ee', '#d6ead2'),
          (Brightness.dark, '#0e2233', '#17281c'),
        ]) {
      final String? json = style.jsonFor(brightness);

      expect(_rule(json, 'water', 'geometry')!['stylers'], <Object>[
        <String, String>{'color': water},
      ]);
      expect(_rule(json, 'poi.park', 'geometry')!['stylers'], <Object>[
        <String, String>{'color': park},
      ]);
    }
    expect(style.colorsFor(Brightness.dark), _dark);
  });

  test('shops and transit stay until they are hidden', () {
    final MapStyle open = MapStyle.calm();
    final MapStyle quiet = MapStyle.calm(hidesShops: true, hidesTransit: true);

    expect(_rule(open.light, 'poi.business'), isNull);
    expect(_rule(open.light, 'transit'), isNull);
    for (final String? json in <String?>[quiet.light, quiet.dark]) {
      for (final String feature in <String>['poi.business', 'transit']) {
        expect(_rule(json, feature)!['stylers'], <Object>[
          <String, String>{'visibility': 'off'},
        ]);
      }
    }
  });

  test('styles are equal by what they draw', () {
    expect(MapStyle.calm(light: _light), MapStyle.calm(light: _light));
    expect(
      MapStyle.calm(light: _light).hashCode,
      MapStyle.calm(light: _light).hashCode,
    );
    expect(MapStyle.calm(light: _light), isNot(MapStyle.calm()));
  });
}
