import 'dart:ui' show Brightness, Size;

import 'package:flutter/foundation.dart';

import 'mark_figure.dart';

/// What makes one bitmap different from another. Marks with an equal look share
/// a bitmap.
@immutable
final class MarkLook {
  /// The look of [figure] on this phone, now.
  MarkLook(MarkFigure figure, {required this.brightness, required this.ratio})
    : name = figure.look,
      size = figure.size,
      selected = figure.mark.selected;

  /// What the picture shows, from the mark's `cacheKey`.
  final Object name;

  /// The size of the picture in logical pixels.
  final Size size;

  /// Whether the picture is that of a chosen mark.
  final bool selected;

  /// Whether the app is light or dark.
  final Brightness brightness;

  /// Physical pixels for each logical one.
  final double ratio;

  @override
  bool operator ==(Object other) =>
      other is MarkLook &&
      other.name == name &&
      other.size == size &&
      other.selected == selected &&
      other.brightness == brightness &&
      other.ratio == ratio;

  @override
  int get hashCode => Object.hash(name, size, selected, brightness, ratio);
}
