import 'package:flutter/widgets.dart';

import 'map_position.dart';

/// Draws the picture of a mark, chosen or not.
typedef MapMarkBuilder = Widget Function(BuildContext context, bool selected);

/// One place on a map.
///
/// ```dart
/// MapMark(
///   id: place.id,
///   position: MapPosition(place.latitude, place.longitude),
///   label: place.name,
///   selected: place.id == selectedId,
///   size: const Size(44, 44),
///   cacheKey: place.kind,
///   builder: (context, selected) => PlaceBadge(place.kind, active: selected),
/// )
/// ```
@immutable
final class MapMark {
  /// A mark at [position]. Without a [builder] it is a plain pin in the
  /// `primary` colour of the app's theme, whose tip stands on the position.
  const MapMark({
    required this.id,
    required this.position,
    required this.label,
    this.selected = false,
    this.builder,
    this.size = const Size(40, 40),
    this.anchor = Alignment.center,
    this.cacheKey,
    this.images = const <ImageProvider>[],
  });

  /// Names the mark in `onMarkTap`. Unique among the marks of one map.
  final String id;

  /// Where the mark stands.
  final MapPosition position;

  /// What a screen reader says for the mark.
  final String label;

  /// Whether this is the chosen place. It is passed to [builder], and the mark
  /// lies on top of the others.
  final bool selected;

  /// The picture, laid out in [size].
  ///
  /// On a Google map it is drawn into a bitmap once for each look, see
  /// [cacheKey], so it cannot move and nothing inside it can be tapped. What
  /// reaches out of [size], such as a shadow, is cut off.
  final MapMarkBuilder? builder;

  /// The size of the picture in logical pixels. A plain pin has its own.
  final Size size;

  /// The point of the picture that stands on [position]:
  /// [Alignment.bottomCenter] for a pin, [Alignment.center] for a round badge.
  /// A plain pin has its own.
  final Alignment anchor;

  /// Names the look of the picture: marks with an equal key share one bitmap,
  /// and a changed key draws a new one. It has to name everything [builder]
  /// draws except what the package adds itself: [selected], [size], the
  /// brightness and the pixel ratio.
  ///
  /// Null takes [id]: each mark has a bitmap of its own, which stays as it is
  /// for as long as the mark is on the map.
  final Object? cacheKey;

  /// The images [builder] shows, such as a photo from the network.
  ///
  /// A Google map draws the picture at once, and a second time when all of them
  /// are loaded or have failed. An image that is not named here is missing from
  /// the bitmap unless it was in memory already.
  final List<ImageProvider> images;

  /// The key of the widget the pretended map draws for the mark [id], for a
  /// test that taps it: `tester.tap(find.byKey(MapMark.keyOf('a')))`.
  static Key keyOf(String id) => ValueKey<String>('magic_google_maps.mark.$id');
}
