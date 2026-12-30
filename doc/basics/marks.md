# Marks

A `MapMark` puts a place on a map, as a plain pin or with a Flutter widget as its picture.

- [Basic Usage](#basic-usage)
- [Options](#options)
- [One Bitmap for Each Look](#one-bitmap-for-each-look)
- [Photos](#photos)
- [Selection](#selection)
- [Gotchas](#gotchas)
- [Related Documentation](#related-documentation)

<a name="basic-usage"></a>
## Basic Usage

```dart
import 'package:flutter/widgets.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

const MapMark pin = MapMark(
  id: 'harbour',
  position: MapPosition(41.0214, 28.9756),
  label: 'Harbour',
);

MapMark numbered(int number, MapPosition position, {bool selected = false}) =>
    MapMark(
      id: 'stop-$number',
      position: position,
      label: 'Stop $number',
      selected: selected,
      size: const Size(36, 36),
      cacheKey: number,
      builder: (BuildContext context, bool selected) => DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Color(selected ? 0xFF4F46E5 : 0xFF6B7280),
        ),
        child: Center(
          child: Text(
            '$number',
            style: const TextStyle(color: Color(0xFFFFFFFF), fontSize: 16),
          ),
        ),
      ),
    );
```

A mark without a `builder` is a pin in the colour `primary` of the app's `WindTheme`, or a blue one without a theme. Google's red pin never appears.

<a name="options"></a>
## Options

| Option | Default | Meaning |
|:-------|:--------|:--------|
| `id` | required | Names the mark in `onMarkTap`. Unique in its map |
| `position` | required | Where it stands |
| `label` | required | What a screen reader says |
| `selected` | `false` | Whether it is the chosen one. It lies above the others, and `builder` hears of it |
| `builder` | none | The picture, `(context, selected)` to a widget |
| `size` | `40 x 40` | The size of the picture in logical pixels. A plain pin has its own |
| `anchor` | `Alignment.center` | The point of the picture that stands on `position`. `Alignment.bottomCenter` for a pin of your own |
| `cacheKey` | the `id` | Names the look of the picture |
| `images` | none | The images the picture shows |

<a name="one-bitmap-for-each-look"></a>
## One Bitmap for Each Look

Google's map takes pictures, not widgets. The package lays the widget out beside the map, in the app's own tree with its theme and fonts, draws it into a bitmap at the pixel ratio of the phone and hands that over. It does so once for each look:

| Part of a look | From |
|:---------------|:-----|
| What the picture shows | `cacheKey`, or `id` without one |
| Whether it is chosen | `selected` |
| Its size | `size` |
| Light or dark | The brightness of the map |
| Sharpness | The pixel ratio of the phone |

So twenty shops with one badge and `cacheKey: 'shop'` need two bitmaps, a plain one and a chosen one. Put everything else that changes the picture into the key; a record such as `(kind, count)` works. A mark keeps its old picture on the map until the new one is drawn, and a look that was drawn before comes back without drawing.

Because it is a picture, it does not animate and nothing in it can be tapped apart from the mark. Shadows have to fit into `size`.

<a name="photos"></a>
## Photos

Name the images of the picture in `images`:

```dart
import 'package:flutter/widgets.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

MapMark photoMark(String id, MapPosition position, String url) => MapMark(
  id: id,
  position: position,
  label: 'Photo',
  size: const Size(48, 48),
  cacheKey: url,
  images: <ImageProvider>[NetworkImage(url)],
  builder: (BuildContext context, bool selected) => ClipOval(
    child: ColoredBox(
      color: const Color(0xFFE5E7EB),
      child: Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox.expand(),
      ),
    ),
  ),
);
```

The mark is on the map at once, here as a grey circle, and is drawn a second time when every image has loaded or failed. An image that fails leaves whatever the widget shows without it, so give it an `errorBuilder`.

<a name="selection"></a>
## Selection

The map holds no selection. Keep the chosen id in the state of the page and pass `selected: place.id == chosenId`. A tap on a mark calls `onMarkTap` and changes nothing by itself; a tap beside the marks calls `onMapTap`, which is where most pages clear the choice.

<a name="gotchas"></a>
## Gotchas

| Mistake | Fix |
|:--------|:----|
| A picture that does not change with its data | Name the data in `cacheKey` |
| A photo that never appears on a phone | Name it in `images` |
| A shadow with a hard edge | Make `size` large enough for it |
| A mark that is hard to hit | The whole `size` takes the tap. 44 logical pixels are a good size |
| A new object without `==` as `cacheKey` | Each build would draw again. Use a string, a number, an enum or a record |
| Two marks with one id | An assertion fails in a debug build. Make ids unique |

<a name="related-documentation"></a>
## Related Documentation

- [Map](map.md): the widget that shows the marks.
- [Style](style.md): the ground below them.
- [Testing](../guides/testing.md): tapping marks and asserting on the map in a test.
