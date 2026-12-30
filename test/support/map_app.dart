import 'package:flutter/widgets.dart';

/// Puts [child] at the upper left corner in a box of [size], under the least a
/// map needs.
Widget mapApp(
  Widget child, {
  Size size = const Size(390, 600),
  Brightness brightness = Brightness.light,
  bool disableAnimations = false,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: MediaQueryData(
      platformBrightness: brightness,
      disableAnimations: disableAnimations,
      devicePixelRatio: 2,
    ),
    child: Align(
      alignment: Alignment.topLeft,
      child: SizedBox.fromSize(size: size, child: child),
    ),
  ),
);
