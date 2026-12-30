# Testing

Test and run a page with a map without a phone, a key or a mocking library: a pretended map takes Google's place, and `MagicGoogleMaps.fake` asserts on it.

- [The Pretended Map](#the-pretended-map)
- [Tapping and Dragging](#tapping-and-dragging)
- [The Fake](#the-fake)
- [Assertions](#assertions)
- [Running the App](#running-the-app)
- [Gotchas](#gotchas)
- [Related Documentation](#related-documentation)

<a name="the-pretended-map"></a>
## The Pretended Map

Under `flutter test` and on the `flutter-tester` device, `MagicMap` draws with Flutter only. Nothing has to be set up.

| Same as on a phone | Different |
|:-------------------|:----------|
| The marks, their size, anchor and selection | They are real widgets and not bitmaps, so `cacheKey` and `images` do nothing |
| Taps on marks and beside them | A tap on the map answers at once |
| Dragging and pinching, `moveTo`, `fit`, `padding`, `onMoved` | `rotates` and `tilts` do nothing. The mouse wheel zooms |
| Positions and pixels: the same projection | The streets, blocks, parks and water are invented. One place always looks the same |
| The semantics of the marks | JSON in `MapStyle` is not read |

<a name="tapping-and-dragging"></a>
## Tapping and Dragging

Each mark has a key:

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

const MapPosition harbour = MapPosition(41.0214, 28.9756);

void main() {
  testWidgets('a tap names the mark, a drag moves the map', (
    WidgetTester tester,
  ) async {
    final List<String> taps = <String>[];
    final List<MapView> views = <MapView>[];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MagicMap(
          position: harbour,
          marks: const <MapMark>[
            MapMark(id: 'harbour', position: harbour, label: 'Harbour'),
          ],
          onMarkTap: taps.add,
          onMoved: views.add,
        ),
      ),
    );

    await tester.tap(find.byKey(MapMark.keyOf('harbour')));
    expect(taps, <String>['harbour']);

    await tester.drag(find.byType(MagicMap), const Offset(0, 120));
    await tester.pump();
    expect(views.single.position.latitude, greaterThan(harbour.latitude));
  });
}
```

A mark outside the view has its key too, at the nearest edge, but takes no taps from a finger. Use the fake to tap it.

<a name="the-fake"></a>
## The Fake

`MagicGoogleMaps.fake()` installs a `FakeMagicGoogleMaps`: the pretended map with a record. Call it before the page is built, and `MagicGoogleMaps.unfake()` in `tearDown`.

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_google_maps/magic_google_maps.dart';
import 'package:magic_google_maps/testing.dart';

const MapPosition harbour = MapPosition(41.0214, 28.9756);
const MapPosition garden = MapPosition(41.0131, 28.9805);

void main() {
  tearDown(MagicGoogleMaps.unfake);

  testWidgets('a tap on a mark shows its place', (WidgetTester tester) async {
    final FakeMagicGoogleMaps maps = MagicGoogleMaps.fake();
    final MagicMapController controller = MagicMapController();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MagicMap(
          position: harbour,
          controller: controller,
          marks: const <MapMark>[
            MapMark(id: 'garden', position: garden, label: 'Garden'),
          ],
          onMarkTap: (_) => controller.moveTo(garden, zoom: 17),
        ),
      ),
    );

    maps.tapMark('garden');
    await tester.pumpAndSettle();

    maps.assertMoved();
    maps.assertShows(garden);
    expect(maps.view!.zoom, 17);
  });
}
```

| Member | Meaning |
|:-------|:--------|
| `tapMark(id)` | Taps a mark, in view or not. Fails when it is not there or nobody listens |
| `tapMap(position)` | Taps the map at a place. Fails when nobody listens |
| `marks` | The marks on the map |
| `view` | What the map shows, or `null` before there is one |
| `moves` | The cameras the controller asked for, oldest first |

With more than one map, the fake speaks of the one built last among those that are still there.

<a name="assertions"></a>
## Assertions

Each assertion throws an `AssertionError` that says what happened instead.

| Assertion | Passes when |
|:----------|:------------|
| `assertMark(id)` | The mark is on the map |
| `assertMarks(ids)` | The map has these marks and no others, in any order |
| `assertSelected(id)` | This mark, and no other, is selected |
| `assertNothingSelected()` | No mark is selected |
| `assertShows(position)` | The position lies in the part the padding leaves free |
| `assertMoved()` | A controller moved the camera |
| `assertNotMoved()` | No controller did. A drag does not count |

<a name="running-the-app"></a>
## Running the App

`flutter run -d flutter-tester` runs the whole app without a window, and its map is the pretended one. For another platform, such as desktop or the web during development, set the driver in an env file of its own. Do not set it in `.env`: every build takes that file along, so a release on a phone would show the invented streets. `maps:doctor` warns when it does.

Copy `.env` to `.env.pretended` and add the line:

```bash
# .env.pretended
MAPS_DRIVER=pretended
```

List the file under `flutter: assets:` in `pubspec.yaml`, next to `.env`, and let `main` take the name from the command line:

```dart
await Magic.init(
  envFileName: const String.fromEnvironment('ENV_FILE', defaultValue: '.env'),
  configFactories: [
    // ...
  ],
);
```

```bash
flutter run -d chrome --dart-define=ENV_FILE=.env.pretended
```

The app reads one env file, so `.env.pretended` holds every value the app needs. Like `.env` it has to be there at build time, and holds no secrets. A release build on a phone draws the pretended map only when the config says so.

<a name="gotchas"></a>
## Gotchas

| Mistake | Fix |
|:--------|:----|
| Asserting on the camera right after a move | It glides: `await tester.pumpAndSettle()` first |
| Calling `MagicGoogleMaps.fake()` after the page is built | A map keeps the driver it was built with |
| Leaving the fake in place | It is a static that `Magic.flush()` does not clear. Call `unfake` in `tearDown` |
| Comparing the ground with a picture of the real place | It is invented |

<a name="related-documentation"></a>
## Related Documentation

- [Map](../basics/map.md): the widget under test.
- [Installation](../getting-started/installation.md): the config and the key.
