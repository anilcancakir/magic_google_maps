import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../camera/map_camera.dart';
import '../camera/map_projection.dart';
import '../camera/web_mercator.dart';
import '../map_mark.dart';
import '../map_position.dart';
import '../marks/mark_figure.dart';
import '../marks/mark_semantics.dart';
import 'map_driver.dart';
import 'pretended_ground.dart';

/// Draws the whole map in Flutter: invented streets, the real marks as widgets,
/// and a camera that moves with the projection Google uses.
///
/// It needs no key, no network and no phone. What it shows is not a map of the
/// place. It does not turn or tilt.
final class PretendedMapDriver implements MapDriver {
  /// The pretended map.
  const PretendedMapDriver();

  @override
  Widget build(BuildContext context, MapScene scene) =>
      _PretendedMap(scene: scene);
}

class _PretendedMap extends StatefulWidget {
  const _PretendedMap({required this.scene});

  final MapScene scene;

  @override
  State<_PretendedMap> createState() => _PretendedMapState();
}

class _PretendedMapState extends State<_PretendedMap>
    with SingleTickerProviderStateMixin
    implements MapCameraPort {
  late final AnimationController _glide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  )..addListener(_onGlide);

  late MapCamera _camera = widget.scene.start;
  late MapCamera _from = _camera;
  late MapCamera _to = _camera;
  Size _size = Size.zero;
  Offset _finger = Offset.zero;
  Offset? _touchedAt;
  double _pinchStart = 0;
  int _fingers = 0;
  bool _owesRest = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.scene.onReady(this);
    });
  }

  @override
  void dispose() {
    _glide.dispose();
    super.dispose();
  }

  MapProjection _projectionOf(MapCamera camera) =>
      MapProjection(camera: camera, size: _size, padding: widget.scene.padding);

  @override
  MapProjection get projection =>
      _projectionOf(_glide.isAnimating ? _to : _camera);

  @override
  void move(MapCamera camera, {required bool animated}) {
    final bool glides = animated && !MediaQuery.disableAnimationsOf(context);
    _glide.stop();
    _from = _camera;
    _to = camera;
    if (glides) {
      unawaited(_glide.forward(from: 0));
      return;
    }

    setState(() => _camera = camera);
    _restSoon();
  }

  void _onGlide() {
    if (_glide.isCompleted) {
      setState(() => _camera = _to);
      _restSoon();
      return;
    }

    final double part = Curves.easeInOut.transform(_glide.value);
    final Offset from = WebMercator.project(_from.position);
    final Offset distance = WebMercator.project(_to.position) - from;
    final Offset way = Offset(WebMercator.shortWay(distance.dx), distance.dy);
    setState(
      () => _camera = _to.copyWith(
        position: WebMercator.unproject(from + way * part),
        zoom: _from.zoom + (_to.zoom - _from.zoom) * part,
      ),
    );
  }

  void _restSoon() {
    scheduleMicrotask(() {
      if (mounted) widget.scene.onRest(_projectionOf(_camera).view);
    });
  }

  /// Keeps what lay under [from] under [to], at [zoom].
  void _hold(Offset from, Offset to, double zoom) {
    final MapProjection before = _projectionOf(_camera);
    setState(
      () => _camera = before.cameraHolding(
        before.toPosition(from),
        to,
        zoom: zoom,
      ),
    );
  }

  void _onScaleStart(ScaleStartDetails details) {
    _glide.stop();
    // The recognizer reports where the finger is once a drag is sure, which is
    // some way from where it took hold of the map.
    _finger = details.pointerCount == 1
        ? _touchedAt ?? details.localFocalPoint
        : details.localFocalPoint;
    _touchedAt = null;
    _pinchStart = _camera.zoom;
  }

  void _onFinger(PointerDownEvent event) {
    if (_fingers == 0) _touchedAt = event.localPosition;
    _fingers++;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    _hold(
      _finger,
      details.localFocalPoint,
      _pinchStart + math.log(details.scale) / math.ln2,
    );
    _finger = details.localFocalPoint;
  }

  /// The gesture also ends when one of two fingers leaves, and the other one
  /// may then leave without starting another: the map rests when the last
  /// finger is gone.
  void _onScaleEnd(ScaleEndDetails _) {
    _owesRest = true;
    _restWithoutFingers();
  }

  void _onFingerGone(PointerEvent _) {
    _fingers--;
    _restWithoutFingers();
  }

  void _restWithoutFingers() {
    if (_fingers > 0 || !_owesRest) return;

    _owesRest = false;
    _restSoon();
  }

  void _onWheel(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;

    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      _glide.stop();
      _hold(
        event.localPosition,
        event.localPosition,
        _camera.zoom - event.scrollDelta.dy / 200,
      );
      _restSoon();
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (BuildContext context, BoxConstraints constraints) {
      _size = constraints.biggest;
      final MapScene scene = widget.scene;
      final MapProjection shown = _projectionOf(_camera);
      final Widget map = ClipRect(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: CustomPaint(
                painter: PretendedGround(
                  projection: shown,
                  colors: scene.style.colorsFor(scene.brightness),
                ),
              ),
            ),
            for (final MapMark mark in scene.marks)
              if (!mark.selected) _mark(context, mark, shown),
            for (final MapMark mark in scene.marks)
              if (mark.selected) _mark(context, mark, shown),
          ],
        ),
      );

      return scene.interactive ? _gestures(map) : map;
    },
  );

  Widget _gestures(Widget map) {
    // A list around the map wins a vertical drag after 18 logical pixels; the
    // map's own drag needs twice its touch slop.
    final DeviceGestureSettings? settings = widget.scene.claimsGestures
        ? const DeviceGestureSettings(touchSlop: 4)
        : MediaQuery.maybeGestureSettingsOf(context);
    final ValueChanged<MapPosition>? onMapTap = widget.scene.onMapTap;

    return Listener(
      onPointerDown: _onFinger,
      onPointerUp: _onFingerGone,
      onPointerCancel: _onFingerGone,
      onPointerSignal: _onWheel,
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        gestures: <Type, GestureRecognizerFactory>{
          ScaleGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<ScaleGestureRecognizer>(
                ScaleGestureRecognizer.new,
                (ScaleGestureRecognizer recognizer) => recognizer
                  ..onStart = _onScaleStart
                  ..onUpdate = _onScaleUpdate
                  ..onEnd = _onScaleEnd
                  ..gestureSettings = settings,
              ),
          if (onMapTap != null)
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  TapGestureRecognizer.new,
                  (TapGestureRecognizer recognizer) =>
                      recognizer.onTapUp = (TapUpDetails details) => onMapTap(
                        _projectionOf(_camera)
                            .toPosition(details.localPosition),
                      ),
                ),
        },
        child: map,
      ),
    );
  }

  Widget _mark(BuildContext context, MapMark mark, MapProjection shown) {
    final MarkFigure figure = MarkFigure.of(context, mark);
    final Rect box = figure.boxAt(shown.toScreen(mark.position));
    final bool isInView = box.overlaps(Offset.zero & _size);
    final ValueChanged<String>? onMarkTap = widget.scene.onMarkTap;
    final VoidCallback? onTap = onMarkTap == null
        ? null
        : () => onMarkTap(mark.id);

    // Outside the view only the screen reader needs the mark.
    return Positioned.fromRect(
      key: MapMark.keyOf(mark.id),
      rect: isInView ? box : MarkSemantics.reachable(box, _size),
      child: isInView
          ? GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              // A mark keeps its tap from the map also where nobody listens
              // for it, as Google's markers do.
              onTap: onTap ?? (widget.scene.interactive ? () {} : null),
              child: MarkSemantics(
                label: mark.label,
                selected: mark.selected,
                onTap: onTap,
                child: figure.child,
              ),
            )
          : MarkSemantics(
              label: mark.label,
              selected: mark.selected,
              onTap: onTap,
            ),
    );
  }
}
