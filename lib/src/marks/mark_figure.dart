import 'package:flutter/widgets.dart';

import '../map_mark.dart';
import 'plain_pin.dart';

/// What a mark looks like once the plain pin has stood in for a missing
/// picture.
@immutable
final class MarkFigure {
  const MarkFigure._({
    required this.mark,
    required this.size,
    required this.anchor,
    required this.look,
    required this.child,
  });

  /// The figure of [mark] under [context].
  factory MarkFigure.of(BuildContext context, MapMark mark) {
    final MapMarkBuilder? builder = mark.builder;
    if (builder == null) {
      final Color color = PlainPin.colorOf(context);

      return MarkFigure._(
        mark: mark,
        size: PlainPin.size,
        anchor: Alignment.bottomCenter,
        look: (PlainPin, color),
        child: PlainPin(color: color, selected: mark.selected),
      );
    }

    return MarkFigure._(
      mark: mark,
      size: mark.size,
      anchor: mark.anchor,
      look: mark.cacheKey ?? (MapMark, mark.id),
      child: Builder(
        builder: (BuildContext context) => builder(context, mark.selected),
      ),
    );
  }

  /// The mark this is the figure of.
  final MapMark mark;

  /// The box of the picture in logical pixels.
  final Size size;

  /// The point of the box that stands on the position.
  final Alignment anchor;

  /// What the picture shows, apart from its size, whether it is chosen, and
  /// what the phone adds.
  final Object look;

  /// The picture itself.
  final Widget child;

  /// Where the box lies when the mark's position is at [spot].
  Rect boxAt(Offset spot) => (spot - anchor.alongSize(size)) & size;
}
