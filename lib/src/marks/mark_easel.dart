import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'mark_figure.dart';

/// Receives the PNG of a mark, its last one when [isLast].
typedef MarkDrawn = void Function(Uint8List png, {required bool isLast});

/// Draws one mark into a PNG, in the app's own tree so that its theme, fonts
/// and images are there, but out of sight.
///
/// It hands over a first picture as soon as it is painted, and a last one when
/// the images of the mark have loaded or failed. Where they were in memory
/// already, the first one is the last one. While the theme changes it hands
/// over none: a builder that reads the theme would be painted between the two.
class MarkEasel extends StatefulWidget {
  /// An easel for [figure] at [ratio] physical pixels for each logical one.
  const MarkEasel({
    required this.figure,
    required this.ratio,
    required this.isThemeChanging,
    required this.onRepaint,
    required this.onDrawn,
    super.key,
  });

  /// What to draw.
  final MarkFigure figure;

  /// Physical pixels for each logical one.
  final double ratio;

  /// Whether the theme of the app may still be on its way to another one.
  final bool isThemeChanging;

  /// Called after each paint while [isThemeChanging].
  final VoidCallback onRepaint;

  /// Called with each picture.
  final MarkDrawn onDrawn;

  @override
  State<MarkEasel> createState() => _MarkEaselState();
}

class _MarkEaselState extends State<MarkEasel> {
  /// Some Android phones hand out an empty bitmap at times
  /// (`Picture.toImage` before Flutter 3.50.3). After this many the mark is
  /// taken to be empty.
  static const int _attempts = 3;

  final GlobalKey _canvas = GlobalKey();
  bool _isLoading = false;
  bool _hasLoaded = false;
  bool _isPainted = false;
  bool _isDone = false;
  int _turn = 0;
  int _empty = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_isLoading) return;
    _isLoading = true;

    final List<ImageProvider> images = widget.figure.mark.images;
    if (images.isEmpty) {
      _hasLoaded = true;
      return;
    }
    // A failure is answered by the widget that shows the image, which has an
    // errorBuilder for it; here it only ends the waiting.
    unawaited(
      Future.wait(<Future<void>>[
        for (final ImageProvider image in images)
          precacheImage(image, context, onError: (_, _) {}),
      ]).then((_) => _onLoaded()),
    );
  }

  @override
  void didUpdateWidget(MarkEasel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isThemeChanging && !widget.isThemeChanging) {
      _canvas.currentContext?.findRenderObject()?.markNeedsPaint();
    }
  }

  Future<void> _onLoaded() async {
    if (!mounted) return;
    _hasLoaded = true;
    // The picture with the images has tries of its own.
    _empty = 0;
    if (!_isPainted) return;

    // The image widget paints what it was just given in the next frame.
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) unawaited(_draw());
  }

  void _onPainted() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _isDone) return;
      _isPainted = true;
      if (widget.isThemeChanging) widget.onRepaint();
      unawaited(_draw());
    });
  }

  Future<void> _draw() async {
    if (_isDone || widget.isThemeChanging) return;
    final int turn = ++_turn;
    final bool isLast = _hasLoaded;
    final RenderRepaintBoundary canvas =
        _canvas.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = await canvas.toImage(pixelRatio: widget.ratio);
    final Uint8List png;
    try {
      if (await _isEmpty(image) && ++_empty < _attempts) {
        if (mounted) canvas.markNeedsPaint();
        return;
      }
      png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer
          .asUint8List();
    } finally {
      image.dispose();
    }

    // A newer picture is on its way.
    if (!mounted || _isDone || turn != _turn) return;
    _isDone = isLast;
    widget.onDrawn(png, isLast: isLast);
  }

  static Future<bool> _isEmpty(ui.Image image) async {
    final Uint8List pixels = (await image.toByteData())!.buffer.asUint8List();
    for (int alpha = 3; alpha < pixels.length; alpha += 4) {
      if (pixels[alpha] != 0) return false;
    }

    return true;
  }

  @override
  Widget build(BuildContext context) => _PaintListener(
    key: _canvas,
    onPainted: _onPainted,
    child: SizedBox.fromSize(
      size: widget.figure.size,
      child: widget.figure.child,
    ),
  );
}

/// A repaint boundary that says when it was painted, so that nothing is drawn
/// from a map that stands in a hidden tab.
class _PaintListener extends SingleChildRenderObjectWidget {
  const _PaintListener({
    required this.onPainted,
    required Widget super.child,
    super.key,
  });

  final VoidCallback onPainted;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPaintListener(onPainted);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPaintListener renderObject,
  ) => renderObject.onPainted = onPainted;
}

class _RenderPaintListener extends RenderRepaintBoundary {
  _RenderPaintListener(this.onPainted);

  VoidCallback onPainted;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    onPainted();
  }
}
