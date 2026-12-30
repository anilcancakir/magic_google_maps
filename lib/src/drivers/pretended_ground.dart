import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../camera/map_projection.dart';
import '../map_colors.dart';

/// Draws streets, blocks, parks and water that depend on nothing but the place:
/// the same position and zoom always look the same.
///
/// Streets and patches belong to the zoom step at which they first appear, and
/// stay where they are when the map comes closer, as on a real map.
class PretendedGround extends CustomPainter {
  /// The ground under [projection].
  const PretendedGround({required this.projection, required this.colors});

  /// Which part of the world is shown.
  final MapProjection projection;

  /// The colours of the ground.
  final MapColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = colors.ground);

    // The finest step has cells of 128 to 256 logical pixels.
    final int finest = projection.camera.zoom.floor() + 1;
    final Rect world = Rect.fromPoints(
      projection.worldAt(Offset.zero),
      projection.worldAt(size.bottomRight(Offset.zero)),
    );
    final double scale = size.width / world.width;
    Rect onScreen(Rect part) => Rect.fromLTRB(
      (part.left - world.left) * scale,
      (part.top - world.top) * scale,
      (part.right - world.left) * scale,
      (part.bottom - world.top) * scale,
    );

    _paintPatches(canvas, world, finest, onScreen);
    _paintBlocks(canvas, world, finest, onScreen);
    _paintStreets(canvas, world, finest, onScreen);
  }

  void _paintPatches(
    Canvas canvas,
    Rect world,
    int finest,
    Rect Function(Rect) onScreen,
  ) {
    for (int step = math.max(finest - 3, 0); step < finest; step++) {
      _eachCell(world, step, (Rect cell, double chance) {
        if (chance > 0.09) return;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            onScreen(cell.deflate(cell.width * 0.04)),
            const Radius.circular(24),
          ),
          Paint()..color = chance < 0.03 ? colors.water : colors.park,
        );
      });
    }
  }

  void _paintBlocks(
    Canvas canvas,
    Rect world,
    int finest,
    Rect Function(Rect) onScreen,
  ) {
    final Paint paint = Paint()
      ..color = Color.lerp(colors.ground, colors.label, 0.09)!;
    _eachCell(world, finest, (Rect cell, double chance) {
      if (chance < 0.45) return;
      final double side = cell.width;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          onScreen(
            Rect.fromLTWH(
              cell.left + side * 0.28,
              cell.top + side * 0.3,
              side * (0.2 + chance * 0.3),
              side * (0.55 - chance * 0.25),
            ),
          ),
          const Radius.circular(4),
        ),
        paint,
      );
    });
  }

  void _paintStreets(
    Canvas canvas,
    Rect world,
    int finest,
    Rect Function(Rect) onScreen,
  ) {
    final Rect all = onScreen(world);
    for (int age = 0; age <= math.min(5, finest); age++) {
      final int count = 1 << (finest - age);
      final Paint paint = Paint()
        ..color = colors.road
        ..strokeWidth = math.min(4.0 + age * 3, 13);

      void lines(double from, double to, void Function(double at) draw) {
        for (
          int index = (from * count).floor() - 1;
          index <= (to * count).ceil() + 1;
          index++
        ) {
          // An even line is an odd one of a coarser step.
          if (index.isEven && age < finest) continue;
          final double shift = _chance(finest - age, index % count, -1) - 0.5;
          draw((index + shift * 0.3) / count);
        }
      }

      lines(world.left, world.right, (double at) {
        final double x = onScreen(Rect.fromLTWH(at, 0, 0, 0)).left;
        canvas.drawLine(Offset(x, all.top), Offset(x, all.bottom), paint);
      });
      lines(world.top, world.bottom, (double at) {
        final double y = onScreen(Rect.fromLTWH(0, at, 0, 0)).top;
        canvas.drawLine(Offset(all.left, y), Offset(all.right, y), paint);
      });
    }
  }

  /// Visits the cells of [step] that [world] shows, each with a number from 0
  /// to 1 that is always the same for that cell.
  static void _eachCell(
    Rect world,
    int step,
    void Function(Rect cell, double chance) visit,
  ) {
    final int count = 1 << step;
    for (
      int column = (world.left * count).floor();
      column <= (world.right * count).floor();
      column++
    ) {
      for (
        int row = (world.top * count).floor();
        row <= (world.bottom * count).floor();
        row++
      ) {
        visit(
          Rect.fromLTWH(column / count, row / count, 1 / count, 1 / count),
          _chance(step, column % count, row),
        );
      }
    }
  }

  /// A number from 0 to 1 that depends on the arguments only. The products stay
  /// below 2^53, so that a browser counts the same.
  static double _chance(int step, int column, int row) {
    int mixed =
        ((step * 73856093) & 0x7fffffff) ^
        ((column * 19349663) & 0x7fffffff) ^
        ((row * 83492791) & 0x7fffffff);
    for (int round = 0; round < 3; round++) {
      mixed ^= mixed >> 13;
      mixed = (mixed * 48271 + 12820163) & 0x7fffffff;
    }

    return (mixed % 10007) / 10007;
  }

  @override
  bool shouldRepaint(PretendedGround oldDelegate) =>
      oldDelegate.projection.camera != projection.camera ||
      oldDelegate.projection.padding != projection.padding ||
      oldDelegate.projection.size != projection.size ||
      oldDelegate.colors != colors;
}
