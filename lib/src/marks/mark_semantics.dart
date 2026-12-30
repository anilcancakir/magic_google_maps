import 'package:flutter/widgets.dart';

/// One mark for a screen reader: its label, whether it is chosen, and a tap.
class MarkSemantics extends StatelessWidget {
  /// The semantics of a mark that [child] draws, or that something outside
  /// Flutter draws in the same place.
  const MarkSemantics({
    required this.label,
    required this.selected,
    required this.onTap,
    this.child = const SizedBox.expand(),
    super.key,
  });

  /// What the screen reader says.
  final String label;

  /// Whether the mark is the chosen one.
  final bool selected;

  /// What a double tap of the screen reader does, or null for nothing.
  final VoidCallback? onTap;

  /// The picture, whose own semantics are left out.
  final Widget child;

  /// [box] pushed inside a map of [size], so that a mark outside the view is
  /// still there for a screen reader, at the nearest edge.
  static Rect reachable(Rect box, Size size) {
    double inside(double start, double length, double limit) =>
        start.clamp(0.0, (limit - length).clamp(0.0, double.infinity));

    return Offset(
          inside(box.left, box.width, size.width),
          inside(box.top, box.height, size.height),
        ) &
        box.size;
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: label,
    selected: selected,
    button: onTap != null,
    onTap: onTap,
    excludeSemantics: true,
    child: child,
  );
}
