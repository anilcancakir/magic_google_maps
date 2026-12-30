<p align="center">
  <img src="https://raw.githubusercontent.com/anilcancakir/magic_google_maps/master/.github/logo.png" width="120" alt="Magic Google Maps logo" />
</p>

<h1 align="center">Magic Google Maps</h1>

<p align="center">
  <strong>A Google map with your own widgets as marks, and a pretended one for tests that needs no key.</strong><br/>
  The <code>MagicMap</code> widget draws marks from Flutter widgets on Google Maps for Android and iOS, follows the light and dark look of the app, and runs the same page in a widget test on a map drawn in Flutter.
</p>

<p align="center">
  <a href="https://pub.dev/packages/magic_google_maps"><img src="https://img.shields.io/pub/v/magic_google_maps.svg" alt="pub package"></a>
  <a href="https://github.com/anilcancakir/magic_google_maps/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/anilcancakir/magic_google_maps/ci.yml?branch=master&label=CI" alt="CI"></a>
  <a href="https://codecov.io/gh/anilcancakir/magic_google_maps"><img src="https://codecov.io/gh/anilcancakir/magic_google_maps/graph/badge.svg" alt="codecov"></a>
  <a href="https://opensource.org/licenses/MIT"><img src="https://img.shields.io/badge/License-MIT-blue.svg" alt="License: MIT"></a>
  <a href="https://pub.dev/packages/magic_google_maps/score"><img src="https://img.shields.io/pub/points/magic_google_maps" alt="pub points"></a>
</p>

<p align="center">
  <a href="https://anilcancakir.com/magic/docs/google_maps">Documentation</a> ·
  <a href="https://pub.dev/packages/magic_google_maps">pub.dev</a> ·
  <a href="https://github.com/anilcancakir/magic_google_maps/issues">Issues</a>
</p>

## At a glance

| Fact | Value |
|---|---|
| Package | [`magic_google_maps`](https://pub.dev/packages/magic_google_maps) |
| Install | `dart run magic:dowel plugin:install magic_google_maps`, then a key for each platform |
| Import | `package:magic_google_maps/magic_google_maps.dart`, and `package:magic_google_maps/testing.dart` in tests |
| Entry points | `MagicMap` (widget), `MapMark`, `MagicMapController`, `MapStyle`, `MagicGoogleMaps` (facade: the driver and the fake) |
| Platforms | Google's map on Android 7.0 (API 24) and iOS 15.0 and later. The pretended map draws on every platform Flutter has. |
| Requires | Dart >=3.13, Flutter >=3.47, a Google Maps key for each platform |
| Dependencies | `google_maps_flutter` (the map), `magic` (container, config, theme), `dowel` (runs the installer) |
| License | MIT |

## Install

In a [Magic](https://pub.dev/packages/magic) app:

```bash
flutter pub add magic_google_maps
dart run magic:dowel plugin:install magic_google_maps
```

The installer publishes `lib/config/magic_google_maps.dart`, registers `MagicGoogleMapsServiceProvider`, and writes the place of the key into the native files; for an Objective-C app delegate it prints the lines to paste. It asks for no key. Make one for each platform in the [Google Cloud console](https://developers.google.com/maps/documentation/android-sdk/get-api-key) and type them into two files that git ignores:

```
android/maps.properties    MAPS_API_KEY=<the Android key>
ios/Flutter/Maps.xcconfig  MAPS_API_KEY=<the iOS key>
```

Then let the doctor follow the key through the native files. It names what is missing and never prints a key:

```bash
dart run magic:dowel maps:doctor
```

A phone without a key ends the app when the first map opens, and a wrong key leaves the map grey. The [installation page](https://anilcancakir.com/magic/docs/google_maps/getting-started/installation) has every line the installer writes, for an app that adds them by hand.

## Show a map

```dart
import 'package:flutter/widgets.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

class NearbyMap extends StatefulWidget {
  const NearbyMap({super.key});

  @override
  State<NearbyMap> createState() => _NearbyMapState();
}

class _NearbyMapState extends State<NearbyMap> {
  static const Map<String, MapPosition> _places = <String, MapPosition>{
    'Harbour': MapPosition(41.0214, 28.9756),
    'Garden': MapPosition(41.0131, 28.9805),
  };

  final MagicMapController _controller = MagicMapController();
  String? _selected;

  @override
  Widget build(BuildContext context) => MagicMap(
    position: _places['Harbour']!,
    zoom: 14,
    controller: _controller,
    // A sheet covers the lower part: the map keeps its middle above it.
    padding: const EdgeInsets.only(bottom: 320),
    marks: <MapMark>[
      for (final MapEntry<String, MapPosition> place in _places.entries)
        MapMark(
          id: place.key,
          position: place.value,
          label: place.key,
          selected: place.key == _selected,
        ),
    ],
    onMarkTap: (String id) {
      setState(() => _selected = id);
      _controller.moveTo(_places[id]!, zoom: 16);
    },
    onMapTap: (_) => setState(() => _selected = null),
  );
}
```

People scroll and zoom the map; `rotates` and `tilts` let them turn and tilt it. `onMoved` answers a `MapView` (position, zoom, bounds) once the camera rests somewhere else or turned another way. `_controller.fit(positions)` shows several places at once inside the part the padding leaves free. `interactive: false` makes a still map for a card, and `claimsGestures: true` keeps drags on the map inside a page that scrolls. The [map page](https://anilcancakir.com/magic/docs/google_maps/basics/map) covers all of it.

## Your own marks

A mark without a `builder` is a pin in the `primary` colour of the app's theme. With one, any widget is the picture:

```dart
import 'package:flutter/widgets.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

MapMark photoMark({
  required String id,
  required MapPosition position,
  required String name,
  required String photo,
  required bool selected,
}) => MapMark(
  id: id,
  position: position,
  label: name,
  selected: selected,
  size: const Size(48, 48),
  cacheKey: photo,
  images: <ImageProvider>[NetworkImage(photo)],
  builder: (BuildContext context, bool selected) => Container(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(
        color: Color(selected ? 0xFF4F46E5 : 0xFFFFFFFF),
        width: 3,
      ),
      image: DecorationImage(image: NetworkImage(photo), fit: BoxFit.cover),
    ),
  ),
);
```

Google's map takes pictures, not widgets, so the package draws each distinct look into a bitmap once. `cacheKey` names the look and has to change with everything `builder` draws; `selected`, `size`, the brightness and the pixel ratio count by themselves. An image has to stand in `images` too, so that the mark is drawn again when it has loaded. More on the [marks page](https://anilcancakir.com/magic/docs/google_maps/basics/marks).

## Style

```dart
import 'package:magic_google_maps/magic_google_maps.dart';

final MapStyle quiet = MapStyle.calm(hidesShops: true, hidesTransit: true);
```

`MapStyle.calm` builds Google's style JSON for a light and a dark app from five colours (`MapColors`: ground, water, road, label, park). `MapStyle(light: ..., dark: ...)` takes JSON of your own. The map follows the brightness of the app's theme.

## Test

Under `flutter test` and on the `flutter-tester` device the map is drawn in Flutter: invented streets, the real marks as widgets, and the camera of the same projection. No key, no network, no mock:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_google_maps/magic_google_maps.dart';
import 'package:magic_google_maps/testing.dart';

void main() {
  tearDown(MagicGoogleMaps.unfake);

  testWidgets('shows the harbour', (WidgetTester tester) async {
    final FakeMagicGoogleMaps maps = MagicGoogleMaps.fake();
    const MapPosition harbour = MapPosition(41.0214, 28.9756);

    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: MagicMap(
          position: harbour,
          marks: <MapMark>[
            MapMark(id: 'harbour', position: harbour, label: 'Harbour'),
          ],
        ),
      ),
    );

    maps.assertMarks(<String>['harbour']);
    maps.assertShows(harbour);
  });
}
```

`maps.tapMark('harbour')` taps a mark, and so does `tester.tap(find.byKey(MapMark.keyOf('harbour')))`. The config `'driver': 'pretended'` draws the same map on any platform. See the [testing guide](https://anilcancakir.com/magic/docs/google_maps/guides/testing).

## For AI coding agents

| Do | Because |
|----|---------|
| Import only `magic_google_maps.dart`, and `testing.dart` in tests | Everything under `src/` is private. |
| Give `MagicMap` a bounded size | It fills the space it is given. |
| Move the map with a `MagicMapController` | A changed `position` or `zoom` does not move it. |
| Pass `padding` for a sheet over the map | `moveTo` and `fit` use the middle of what is left. |
| Name everything `builder` draws in `cacheKey` | A bitmap is drawn again only when its look changes. |
| List images in `images` | An image that loads later is missing from the bitmap otherwise. |
| Never write a key into a file git tracks, `.env` or Dart | The key belongs to the two native files `maps:install` creates. |
| Run `maps:doctor` when a phone shows a grey map or the app ends | Dart sees neither fault. |
| Use `MagicGoogleMaps.fake()` or the marks' keys in tests | The pretended map is there by itself. |

## Links

- [Documentation](https://anilcancakir.com/magic/docs/google_maps/getting-started/installation): installation, the map, marks, style and testing
- [API reference](https://pub.dev/documentation/magic_google_maps/latest/)
- [llms.txt](llms.txt) and the [agent skill](skills/magic-google-maps/SKILL.md) for AI coding agents: `npx skills add anilcancakir/magic_google_maps`
- [Changelog](CHANGELOG.md)
- [Report an issue](https://github.com/anilcancakir/magic_google_maps/issues)
- [Security policy](SECURITY.md)

## License

MIT, see [LICENSE](LICENSE). Built by [Anılcan Çakır](https://anilcancakir.com).
