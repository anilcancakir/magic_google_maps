# Map

`MagicMap` shows a map with marks, reports taps and where the camera came to rest, and is moved by a `MagicMapController`.

- [Basic Usage](#basic-usage)
- [Options](#options)
- [Moving the Camera](#moving-the-camera)
- [What the Map Shows](#what-the-map-shows)
- [A Sheet over the Map](#a-sheet-over-the-map)
- [Still Maps and Pages That Scroll](#still-maps-and-pages-that-scroll)
- [Screen Readers](#screen-readers)
- [A Driver of Your Own](#a-driver-of-your-own)
- [Gotchas](#gotchas)
- [Related Documentation](#related-documentation)

<a name="basic-usage"></a>
## Basic Usage

```dart
import 'package:flutter/widgets.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

const MapPosition harbour = MapPosition(41.0214, 28.9756);

Widget map({required ValueChanged<String> onSelect}) => MagicMap(
  position: harbour,
  zoom: 14,
  marks: const <MapMark>[
    MapMark(id: 'harbour', position: harbour, label: 'Harbour'),
  ],
  onMarkTap: onSelect,
);
```

The map fills the space it is given, so give it a bounded one: an `Expanded`, a `SizedBox`, or a `Positioned.fill` under a sheet.

<a name="options"></a>
## Options

| Option | Default | Meaning |
|:-------|:--------|:--------|
| `position` | required | The middle of the map at first, a `MapPosition(latitude, longitude)` in WGS 84 degrees |
| `zoom` | `14` | The zoom at first, from 2 to 21 in Google's steps. 14 shows a quarter of a city, 17 a few streets |
| `marks` | none | The [marks](marks.md), each with an id of its own |
| `onMarkTap` | none | Called with the id of a tapped mark |
| `onMapTap` | none | Called with the `MapPosition` of a tap beside the marks |
| `onMoved` | none | Called with a `MapView` once the camera rests somewhere else, or turned another way |
| `padding` | none | What covers the edges of the map, in logical pixels |
| `controller` | none | A `MagicMapController` that moves the camera |
| `style` | `MapStyle.calm()` | The [look of the ground](style.md) |
| `brightness` | the app's | Light or dark. By default that of the `WindTheme`, or of the system without one |
| `interactive` | `true` | Whether the person can move the map and tap on it |
| `rotates`, `tilts` | `false` | Whether two fingers turn or tilt the map |
| `claimsGestures` | `false` | Whether the map keeps its drags where something around it scrolls |
| `excludeFromSemantics` | `false` | Hides the map and its marks from screen readers |

Google's own buttons (toolbar, zoom, compass, my location) are off.

<a name="moving-the-camera"></a>
## Moving the Camera

```dart
import 'package:magic_google_maps/magic_google_maps.dart';

final MagicMapController controller = MagicMapController();

void showOne(MapPosition place) => controller.moveTo(place, zoom: 16);

void showAll(List<MapPosition> places) => controller.fit(places);
```

Hand the controller to the map once, as `controller:`. It belongs to one map at a time and has nothing to dispose.

| Member | Meaning |
|:-------|:--------|
| `moveTo(position, {zoom, animated})` | Puts `position` in the middle, at `zoom` or as close as now |
| `fit(positions, {margin, maxZoom, animated})` | Shows all positions as large as they fit, `margin` (32 logical pixels) away from the edges, so that the pictures of the marks fit too. `maxZoom` (16) is as close as it goes for one place or several near each other. An empty list does nothing |
| `view` | What the map shows, as a `MapView`, or `null` while there is no map. During an animation it is the view the animation ends in |

The camera glides for about 300 milliseconds. It jumps with `animated: false`, and when the system asks for less motion. A move asked for before the map is on the screen is kept, the last one only, and made as soon as the map can move. Neither call returns a `Future`: `onMoved` says when the camera has arrived.

A changed `position` or `zoom` on the widget does not move the map.

<a name="what-the-map-shows"></a>
## What the Map Shows

`onMoved` answers the view once the camera rests somewhere else or turned another way, moved by a finger or by the controller. It is the place for a search in the area:

```dart
import 'package:magic_google_maps/magic_google_maps.dart';

bool isShown(MapView view, MapPosition place) => view.bounds.contains(place);
```

| Member of `MapView` | Meaning |
|:--------------------|:--------|
| `position` | The middle of the part `padding` leaves free |
| `zoom` | The zoom |
| `bounds` | The free part, as `MapBounds(southWest, northEast)`. Its west is larger than its east when the map lies across the date line, and `contains` counts with that |

<a name="a-sheet-over-the-map"></a>
## A Sheet over the Map

Lay the map under the whole page and say what the sheet covers:

```dart
import 'package:flutter/widgets.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

class MapWithSheet extends StatelessWidget {
  const MapWithSheet({required this.controller, required this.list, super.key});

  static const double sheetHeight = 360;

  final MagicMapController controller;
  final Widget list;

  @override
  Widget build(BuildContext context) => Stack(
    children: <Widget>[
      Positioned.fill(
        child: MagicMap(
          position: const MapPosition(41.0214, 28.9756),
          controller: controller,
          padding: const EdgeInsets.only(bottom: sheetHeight),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        height: sheetHeight,
        child: list,
      ),
    ],
  );
}
```

The start, `moveTo`, `fit` and `onMoved` all mean the part above the sheet, and Google's name stays visible there. When the padding changes, the same position moves to the middle of the new free part. Change it when the sheet has settled, not on each frame of a drag.

<a name="still-maps-and-pages-that-scroll"></a>
## Still Maps and Pages That Scroll

`interactive: false` takes every gesture off the map, and a tap goes to what lies around it, such as a card that opens the place. A controller still moves it.

In a page that scrolls, the page takes the vertical drags. `claimsGestures: true` gives every drag that starts on the map to the map; leave room beside it, or the person cannot scroll past.

<a name="screen-readers"></a>
## Screen Readers

Each mark is a button with its `label`, and the chosen one is announced as selected. They are read from the top of the map to the bottom, and one outside the view lies at the nearest edge, so none is out of reach. The nodes follow the camera when it rests.

Where a list on the same page has the same places, the list is easier to use: pass `excludeFromSemantics: true` and the map is left out.

<a name="a-driver-of-your-own"></a>
## A Driver of Your Own

`MagicMap` hands a `MapScene` to a `MapDriver` and hears back from it. The package has two, `GoogleMapDriver` and `PretendedMapDriver`. Bind another one to draw with something else:

```dart
import 'package:flutter/widgets.dart';
import 'package:magic/magic.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

class CountingDriver implements MapDriver {
  int builds = 0;

  @override
  Widget build(BuildContext context, MapScene scene) {
    builds++;

    return const PretendedMapDriver().build(context, scene);
  }
}

void useOwnDriver() =>
    Magic.singleton(MagicGoogleMaps.binding, () => CountingDriver());
```

A driver calls `scene.onReady` once with a `MapCameraPort` the controller moves through, and `scene.onRest` whenever the camera came to rest. `MapCamera` and `MapProjection` do the counting between positions and pixels.

<a name="gotchas"></a>
## Gotchas

| Mistake | Fix |
|:--------|:----|
| Changing `position` to move the map | Use a `MagicMapController` |
| Putting the map into a `Column` or a `ListView` without a height | Give it a bounded size |
| Waiting for `onMoved` to know where the map starts | It is not called for the start. Read `controller.view`, or use the `position` you passed |
| Treating a tap on the map as instant | Google waits about a third of a second for a second tap |
| Expecting a tapped mark to move the camera | Call `moveTo` in `onMarkTap` |
| Animating `padding` with a sheet | Each change sends the camera again. Set it when the sheet rests |
| Building a map on the web or on desktop with the driver `google` | It throws an `UnsupportedError`. Set `magic_google_maps.driver` to `pretended` there |

<a name="related-documentation"></a>
## Related Documentation

- [Marks](marks.md): pictures, sizes, selection and images.
- [Style](style.md): colours for a light and a dark app.
- [Testing](../guides/testing.md): the same page without a phone.
