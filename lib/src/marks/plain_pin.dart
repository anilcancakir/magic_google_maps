import 'package:flutter/widgets.dart';
import 'package:magic/magic.dart' show WindTheme;

/// The mark of a place that brings no picture: a pin in the `primary` colour of
/// the app's theme, larger while it is chosen.
class PlainPin extends StatelessWidget {
  /// A pin in [color].
  const PlainPin({required this.color, required this.selected, super.key});

  /// The box of the pin. Its tip is the middle of the lower edge.
  static const Size size = Size(32, 40);

  /// The colour of the body.
  final Color color;

  /// Whether the pin fills its box, or four fifths of it.
  final bool selected;

  /// The colour a pin takes under [context].
  static Color colorOf(BuildContext context) =>
      WindTheme.maybeDataOf(context)?.getColor('primary', 600) ??
      const Color(0xFF2563EB);

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: size,
    painter: _PinPainter(color: color, scale: selected ? 1 : 0.8),
  );
}

class _PinPainter extends CustomPainter {
  const _PinPainter({required this.color, required this.scale});

  final Color color;
  final double scale;

  @override
  void paint(Canvas canvas, Size size) {
    const Color rim = Color(0xFFFFFFFF);
    const double radius = 13;
    const Offset head = Offset(16, 15);
    final Path body = Path()
      ..addOval(Rect.fromCircle(center: head, radius: radius));
    final Path tail = Path()
      ..moveTo(5.5, 22)
      ..quadraticBezierTo(13, 30, 16, 38)
      ..quadraticBezierTo(19, 30, 26.5, 22)
      ..close();
    final Path pin = Path.combine(PathOperation.union, body, tail);

    canvas
      ..translate(size.width / 2, size.height)
      ..scale(scale)
      ..translate(-size.width / 2, -size.height)
      ..drawPath(pin, Paint()..color = color)
      ..drawPath(
        pin,
        Paint()
          ..color = rim
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      )
      ..drawCircle(head, 4.5, Paint()..color = rim);
  }

  @override
  bool shouldRepaint(_PinPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.scale != scale;
}
