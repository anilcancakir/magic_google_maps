# Style

`MapStyle` says how the ground of a map looks in a light and in a dark app, from a few colours or from Google's style JSON.

- [Basic Usage](#basic-usage)
- [Colours](#colours)
- [JSON of Your Own](#json-of-your-own)
- [Light and Dark](#light-and-dark)
- [Gotchas](#gotchas)
- [Related Documentation](#related-documentation)

<a name="basic-usage"></a>
## Basic Usage

A map without a `style` takes `MapStyle.calm()`: quiet ground, so that the marks stand out. The two switches take off what competes with them:

```dart
import 'package:flutter/widgets.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

final MapStyle quiet = MapStyle.calm(hidesShops: true, hidesTransit: true);

Widget map() =>
    MagicMap(position: const MapPosition(41.0214, 28.9756), style: quiet);
```

| Option of `MapStyle.calm` | Default | Meaning |
|:--------------------------|:--------|:--------|
| `light`, `dark` | `MapColors.light`, `MapColors.dark` | The five colours of each brightness |
| `hidesShops` | `false` | Takes shops, restaurants and other businesses off the map |
| `hidesTransit` | `false` | Takes stations and lines off the map |

Make the style once, outside `build`: it is a value, and equal ones change nothing.

<a name="colours"></a>
## Colours

```dart
import 'package:flutter/widgets.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

final MapStyle warm = MapStyle.calm(
  light: const MapColors(
    ground: Color(0xFFF7F3EC),
    water: Color(0xFFBFD8DC),
    road: Color(0xFFFFFFFF),
    label: Color(0xFF6B5F52),
    park: Color(0xFFDCE6C8),
  ),
);
```

| Colour | Paints |
|:-------|:-------|
| `ground` | The land, and the outline of the labels |
| `water` | Seas, lakes and rivers |
| `road` | Roads of every kind |
| `label` | The text of the labels, and the borders |
| `park` | Parks |

Google takes opaque colours: an alpha is ignored. Leave enough contrast between `label` and `ground`, or the names of the streets cannot be read.

<a name="json-of-your-own"></a>
## JSON of Your Own

`MapStyle(light: ..., dark: ...)` takes style JSON in the format of Google's [style reference](https://developers.google.com/maps/documentation/android-sdk/style-reference), as a string for each brightness. A brightness without JSON has Google's own look, which is a light one.

JSON that Google refuses leaves the look as it was, and the reason goes to `FlutterError.reportError`. The [pretended map](../guides/testing.md) cannot read JSON and takes the default colours.

<a name="light-and-dark"></a>
## Light and Dark

The map follows the `WindTheme` of the app, so a theme switch inside the app changes it too. An app without one follows the system. `MagicMap(brightness: ...)` holds one of the two.

<a name="gotchas"></a>
## Gotchas

| Mistake | Fix |
|:--------|:----|
| A map id from the Google Cloud console | The package takes none: a map id and a style cannot go together |
| A new `MapStyle.calm()` in each `build` | It works, but builds the JSON each time. Keep it in a `final` |
| Hiding the shops to hide every name | `hidesShops` takes businesses off. Schools, parks and streets keep their names |

<a name="related-documentation"></a>
## Related Documentation

- [Map](map.md): the widget the style belongs to.
- [Marks](marks.md): what lies on the ground.
