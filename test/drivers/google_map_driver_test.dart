import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    show GoogleMapsFlutterPlatform;
import 'package:magic/magic.dart' show Magic;
import 'package:magic/testing.dart';
import 'package:magic_google_maps/magic_google_maps.dart';
import 'package:material_ui/material_ui.dart';

import '../support/fake_google_maps.dart';
import '../support/map_app.dart';

const MapPosition _centre = MapPosition(41, 29);
const MapPosition _north = MapPosition(41.01, 29);

/// An image that arrives when a test says so.
class _SlowImage extends ImageProvider<_SlowImage> {
  _SlowImage(this._image);

  final Completer<ImageInfo> _image;

  @override
  Future<_SlowImage> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture<_SlowImage>(this);

  @override
  ImageStreamCompleter loadImage(_SlowImage key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(_image.future);
}

/// Paints nothing and says when it was asked to.
class _Blank extends CustomPainter {
  const _Blank(this.onPaint);

  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_Blank oldDelegate) => false;
}

void main() {
  late FakeGoogleMaps google;

  MagicTest.init();

  setUp(() {
    google = FakeGoogleMaps();
    GoogleMapsFlutterPlatform.instance = google;
    Magic.singleton(MagicGoogleMaps.binding, () => const GoogleMapDriver());
  });

  /// Lets the engine draw the pictures of the marks, which takes real time.
  Future<void> draw(WidgetTester tester) async {
    for (int round = 0; round < 6; round++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  Marker marker(String id) => google.markers[MarkerId(id)]!;

  Map<String, dynamic> icon(String id) =>
      (marker(id).icon.toJson() as List<dynamic>)[1] as Map<String, dynamic>;

  Future<(int, int, Color)> decoded(WidgetTester tester, String id) async {
    final Uint8List png = icon(id)['byteData'] as Uint8List;

    return (await tester.runAsync(() async {
      final ui.Codec codec = await ui.instantiateImageCodec(png);
      final ui.Image image = (await codec.getNextFrame()).image;
      final ByteData pixels = (await image.toByteData())!;
      final int middle =
          (image.height ~/ 2 * image.width + image.width ~/ 2) * 4;

      return (
        image.width,
        image.height,
        Color.fromARGB(
          pixels.getUint8(middle + 3),
          pixels.getUint8(middle),
          pixels.getUint8(middle + 1),
          pixels.getUint8(middle + 2),
        ),
      );
    }))!;
  }

  group('the pictures of the marks', () {
    testWidgets('one look is drawn once and shared, at the pixel ratio', (
      WidgetTester tester,
    ) async {
      final List<String> builds = <String>[];
      MapMark mark(String id, {bool selected = false}) => MapMark(
        id: id,
        position: _centre,
        label: id,
        selected: selected,
        size: const Size(30, 20),
        cacheKey: 'dot',
        builder: (_, bool selected) {
          builds.add('$id $selected');

          return ColoredBox(
            color: selected ? const Color(0xFF00FF00) : const Color(0xFFFF0000),
          );
        },
      );
      Widget app({String? selected}) => mapApp(
        MagicMap(
          position: _centre,
          marks: <MapMark>[
            for (final String id in <String>['a', 'b', 'c'])
              mark(id, selected: id == selected),
          ],
        ),
      );
      await tester.pumpWidget(app());
      expect(google.markers, isEmpty);
      await draw(tester);

      expect(google.markers, hasLength(3));
      expect(builds, <String>['a false']);
      expect(marker('a').icon, same(marker('b').icon));
      expect(await decoded(tester, 'a'), (60, 40, const Color(0xFFFF0000)));
      expect(icon('a')['width'], 30);
      expect(icon('a')['height'], 20);

      // The old picture stays until the new one is there.
      final BitmapDescriptor plain = marker('b').icon;
      await tester.pumpWidget(app(selected: 'b'));
      await tester.pump();
      expect(google.markers, hasLength(3));
      expect(marker('b').icon, same(plain));
      expect(marker('b').zIndexInt, 1);

      await draw(tester);
      expect(builds, <String>['a false', 'b true']);
      expect(await decoded(tester, 'b'), (60, 40, const Color(0xFF00FF00)));
      expect(marker('a').icon, same(plain));

      // Back and forth draws nothing again.
      await tester.pumpWidget(app());
      await tester.pumpWidget(app(selected: 'c'));
      await draw(tester);
      expect(builds, hasLength(2));
      expect(marker('b').icon, same(plain));
    });

    testWidgets('light and dark are two looks', (WidgetTester tester) async {
      final List<Brightness> builds = <Brightness>[];
      Widget app(Brightness brightness) => mapApp(
        MagicMap(
          position: _centre,
          marks: <MapMark>[
            MapMark(
              id: 'a',
              position: _centre,
              label: 'a',
              builder: (BuildContext context, _) {
                builds.add(MediaQuery.platformBrightnessOf(context));

                return const ColoredBox(color: Color(0xFF0000FF));
              },
            ),
          ],
        ),
        brightness: brightness,
      );
      await tester.pumpWidget(app(Brightness.light));
      await draw(tester);
      await tester.pumpWidget(app(Brightness.dark));
      await draw(tester);

      expect(builds, <Brightness>[Brightness.light, Brightness.dark]);
    });

    for (final Duration change in const <Duration>[
      kThemeAnimationDuration,
      Duration(milliseconds: 600),
    ]) {
      testWidgets('a mark waits for a theme that takes $change to change', (
        WidgetTester tester,
      ) async {
        Widget app(Brightness brightness) => MaterialApp(
          theme: ThemeData(
            colorScheme: const ColorScheme.light(primary: Color(0xFFFF0000)),
          ),
          darkTheme: ThemeData(
            colorScheme: const ColorScheme.dark(primary: Color(0xFF00FF00)),
          ),
          themeMode: brightness == Brightness.light
              ? ThemeMode.light
              : ThemeMode.dark,
          themeAnimationDuration: change,
          home: MagicMap(
            position: _centre,
            brightness: brightness,
            marks: <MapMark>[
              MapMark(
                id: 'a',
                position: _centre,
                label: 'a',
                builder: (BuildContext context, _) =>
                    ColoredBox(color: Theme.of(context).colorScheme.primary),
              ),
            ],
          ),
        );
        await tester.pumpWidget(app(Brightness.light));
        await draw(tester);
        final BitmapDescriptor light = marker('a').icon;

        await tester.pumpWidget(app(Brightness.dark));
        await draw(tester);
        expect(marker('a').icon, same(light), reason: 'still changing');

        for (int step = 0; step < 20; step++) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(google.markers, hasLength(1));
        }
        await draw(tester);

        expect((await decoded(tester, 'a')).$3, const Color(0xFF00FF00));
      });
    }

    testWidgets('the picture with its images has tries of its own', (
      WidgetTester tester,
    ) async {
      int paints = 0;
      final Completer<ImageInfo> photo = Completer<ImageInfo>();
      final _SlowImage provider = _SlowImage(photo);
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            marks: <MapMark>[
              MapMark(
                id: 'a',
                position: _centre,
                label: 'a',
                images: <ImageProvider>[provider],
                builder: (_, _) => CustomPaint(
                  painter: _Blank(() => paints++),
                  child: const SizedBox.expand(),
                ),
              ),
            ],
          ),
        ),
      );
      await draw(tester);
      expect(paints, 3);

      photo.complete(
        ImageInfo(
          image: (await tester.runAsync(
            () => createTestImage(width: 4, height: 4),
          ))!,
        ),
      );
      await draw(tester);

      expect(paints, 5);
    });

    testWidgets('a picture with a photo is drawn at once and again with it', (
      WidgetTester tester,
    ) async {
      final Completer<ImageInfo> photo = Completer<ImageInfo>();
      final _SlowImage provider = _SlowImage(photo);
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            marks: <MapMark>[
              MapMark(
                id: 'a',
                position: _centre,
                label: 'a',
                images: <ImageProvider>[provider],
                builder: (_, _) => ColoredBox(
                  color: const Color(0xFFFF0000),
                  child: Image(image: provider, fit: BoxFit.fill),
                ),
              ),
            ],
          ),
        ),
      );
      await draw(tester);
      expect((await decoded(tester, 'a')).$3, const Color(0xFFFF0000));

      photo.complete(
        ImageInfo(
          image: (await tester.runAsync(
            () => createTestImage(width: 4, height: 4),
          ))!,
        ),
      );
      final BitmapDescriptor before = marker('a').icon;
      await draw(tester);

      expect(marker('a').icon, isNot(same(before)));
    });

    testWidgets('a photo that fails leaves the picture without it', (
      WidgetTester tester,
    ) async {
      final Completer<ImageInfo> photo = Completer<ImageInfo>();
      final _SlowImage provider = _SlowImage(photo);
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            marks: <MapMark>[
              MapMark(
                id: 'a',
                position: _centre,
                label: 'a',
                images: <ImageProvider>[provider],
                builder: (_, _) => Image(
                  image: provider,
                  errorBuilder: (_, _, _) =>
                      const ColoredBox(color: Color(0xFF00FF00)),
                ),
              ),
            ],
          ),
        ),
      );
      photo.completeError(StateError('offline'));
      await draw(tester);

      expect((await decoded(tester, 'a')).$3, const Color(0xFF00FF00));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a picture that stays empty is taken after three tries', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            marks: <MapMark>[
              MapMark(
                id: 'a',
                position: _centre,
                label: 'a',
                builder: (_, _) => const SizedBox.expand(),
              ),
            ],
          ),
        ),
      );
      await draw(tester);

      expect(google.markers, hasLength(1));
    });

    testWidgets('a mark without a picture is a pin on its tip', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        mapApp(
          const MagicMap(
            position: _centre,
            marks: <MapMark>[MapMark(id: 'a', position: _centre, label: 'a')],
          ),
        ),
      );
      await draw(tester);

      expect(marker('a').icon, isNot(BitmapDescriptor.defaultMarker));
      expect(marker('a').anchor, const Offset(0.5, 1));
      expect(marker('a').consumeTapEvents, isTrue);
    });

    testWidgets('a mark that goes takes its marker along', (
      WidgetTester tester,
    ) async {
      const MapMark mark = MapMark(id: 'a', position: _centre, label: 'a');
      await tester.pumpWidget(
        mapApp(const MagicMap(position: _centre, marks: <MapMark>[mark])),
      );
      await draw(tester);
      await tester.pumpWidget(mapApp(const MagicMap(position: _centre)));
      await tester.pump();

      expect(google.markers, isEmpty);
    });
  });

  group('the map', () {
    testWidgets("has none of Google's buttons and does not turn", (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(mapApp(const MagicMap(position: _centre)));

      final config = google.configuration;
      expect(config.mapToolbarEnabled, isFalse);
      expect(config.zoomControlsEnabled, isFalse);
      expect(config.compassEnabled, isFalse);
      expect(config.myLocationButtonEnabled, isFalse);
      expect(config.rotateGesturesEnabled, isFalse);
      expect(config.tiltGesturesEnabled, isFalse);
      expect(config.scrollGesturesEnabled, isTrue);
      expect(config.zoomGesturesEnabled, isTrue);
      expect(google.widget!.gestureRecognizers, isEmpty);
    });

    testWidgets('turns, tilts and claims its drags when asked to', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        mapApp(
          const MagicMap(
            position: _centre,
            rotates: true,
            tilts: true,
            claimsGestures: true,
          ),
        ),
      );

      expect(google.configuration.rotateGesturesEnabled, isTrue);
      expect(google.configuration.tiltGesturesEnabled, isTrue);
      expect(
        google.widget!.gestureRecognizers.single.constructor(),
        isA<EagerGestureRecognizer>(),
      );
    });

    testWidgets('a still map takes no gesture', (WidgetTester tester) async {
      await tester.pumpWidget(
        mapApp(
          const MagicMap(
            position: _centre,
            interactive: false,
            rotates: true,
            claimsGestures: true,
          ),
        ),
      );

      expect(google.configuration.scrollGesturesEnabled, isFalse);
      expect(google.configuration.zoomGesturesEnabled, isFalse);
      expect(google.configuration.rotateGesturesEnabled, isFalse);
      expect(google.widget!.gestureRecognizers, isEmpty);
      await tester.tapAt(const Offset(195, 300));
      expect(google.touches, 0);
    });

    testWidgets('the style follows the brightness', (
      WidgetTester tester,
    ) async {
      const MapStyle style = MapStyle(light: '[]', dark: '[{}]');
      Widget app(Brightness brightness) => mapApp(
        const MagicMap(position: _centre, style: style),
        brightness: brightness,
      );
      await tester.pumpWidget(app(Brightness.light));
      expect(google.configuration.style, '[]');

      await tester.pumpWidget(app(Brightness.dark));
      await tester.pump();
      expect(google.configuration.style, '[{}]');
    });

    testWidgets('a style Google refuses is reported', (
      WidgetTester tester,
    ) async {
      google.styleError = 'bad stylers';
      await tester.pumpWidget(
        mapApp(
          const MagicMap(
            position: _centre,
            style: MapStyle(light: 'x'),
          ),
        ),
      );
      await tester.pump();

      expect(
        tester.takeException(),
        isFormatException.having(
          (FormatException error) => error.message,
          'message',
          contains('bad stylers'),
        ),
      );
    });

    testWidgets('taps come back as ids and positions', (
      WidgetTester tester,
    ) async {
      final List<String> marks = <String>[];
      final List<MapPosition> places = <MapPosition>[];
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            marks: const <MapMark>[
              MapMark(id: 'a', position: _centre, label: 'a'),
            ],
            onMarkTap: marks.add,
            onMapTap: places.add,
          ),
        ),
      );
      await draw(tester);

      google
        ..tapMarker('a')
        ..tapMap(const LatLng(40, 28));

      expect(marks, <String>['a']);
      expect(places, <MapPosition>[const MapPosition(40, 28)]);
    });
  });

  group('the camera', () {
    testWidgets('reports a rest after a move, not the one at the start', (
      WidgetTester tester,
    ) async {
      final List<MapView> views = <MapView>[];
      await tester.pumpWidget(
        mapApp(MagicMap(position: _centre, onMoved: views.add)),
      );
      await tester.pump();

      google.rest();
      expect(views, isEmpty);

      google
        ..drag(const CameraPosition(target: LatLng(40, 28), zoom: 11))
        ..rest();
      expect(views.single.position, const MapPosition(40, 28));
      expect(views.single.zoom, 11);
    });

    testWidgets('reports a turn around the same place', (
      WidgetTester tester,
    ) async {
      final List<MapView> views = <MapView>[];
      Widget app({double bottom = 0}) => mapApp(
        MagicMap(
          position: _centre,
          rotates: true,
          padding: EdgeInsets.only(bottom: bottom),
          onMoved: views.add,
        ),
      );
      await tester.pumpWidget(app());
      await tester.pump();
      void turn(double bearing) => google.drag(
        CameraPosition(
          target: const LatLng(41, 29),
          zoom: 14,
          bearing: bearing,
        ),
      );

      turn(359.999999);
      expect(views, isEmpty);

      turn(90);
      expect(views, hasLength(1));
      turn(90.000001);
      expect(views, hasLength(1));

      // Another padding shows other bounds, and nobody moved the camera.
      await tester.pumpWidget(app(bottom: 200));
      await tester.pump();
      google.rest();
      expect(views, hasLength(1));
    });

    testWidgets('keeps its goal over a rest that was on its way', (
      WidgetTester tester,
    ) async {
      final MagicMapController controller = MagicMapController();
      final List<MapView> views = <MapView>[];
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            controller: controller,
            onMoved: views.add,
          ),
        ),
      );
      await tester.pump();

      controller.moveTo(_north, zoom: 17);
      google.rest();
      expect(controller.view!.position, _north);
      expect(controller.view!.zoom, 17);
      expect(views, isEmpty);

      // It arrives, and the map follows the camera again.
      google.drag(const CameraPosition(target: LatLng(41.01, 29), zoom: 17));
      expect(views.single.position, _north);
      google.drag(const CameraPosition(target: LatLng(40, 28), zoom: 11));
      expect(controller.view!.zoom, 11);
    });

    testWidgets('gives its goal up when a finger takes the map', (
      WidgetTester tester,
    ) async {
      final MagicMapController controller = MagicMapController();
      await tester.pumpWidget(
        mapApp(MagicMap(position: _centre, controller: controller)),
      );
      await tester.pump();
      controller.moveTo(_north, zoom: 17);

      final TestGesture finger = await tester.startGesture(
        const Offset(195, 300),
      );
      google.drag(const CameraPosition(target: LatLng(40, 28), zoom: 11));
      await finger.up();

      expect(controller.view!.position, const MapPosition(40, 28));
      expect(controller.view!.zoom, 11);
    });

    testWidgets('glides with the controller, or jumps', (
      WidgetTester tester,
    ) async {
      final MagicMapController controller = MagicMapController();
      Widget app({bool still = false}) => mapApp(
        MagicMap(position: _centre, controller: controller),
        disableAnimations: still,
      );
      await tester.pumpWidget(app());
      await tester.pump();

      controller.moveTo(_north, zoom: 16);
      expect(google.log, <String>['animate']);
      expect(google.glide, const Duration(milliseconds: 300));
      expect(google.cameras.single.target, const LatLng(41.01, 29));
      expect(google.cameras.single.zoom, 16);
      expect(controller.view!.position, _north);

      controller.moveTo(_centre, animated: false);
      expect(google.log.last, 'move');
      expect(google.cameras.last.zoom, 16, reason: 'the zoom it is going to');

      await tester.pumpWidget(app(still: true));
      controller.moveTo(_north);
      expect(google.log.last, 'move');
    });

    testWidgets('keeps the direction and the tilt the person chose', (
      WidgetTester tester,
    ) async {
      final MagicMapController controller = MagicMapController();
      await tester.pumpWidget(
        mapApp(
          MagicMap(
            position: _centre,
            controller: controller,
            rotates: true,
            tilts: true,
          ),
        ),
      );
      await tester.pump();
      google.drag(
        const CameraPosition(
          target: LatLng(40, 28),
          zoom: 11,
          bearing: 30,
          tilt: 20,
        ),
      );

      controller.moveTo(_north);

      expect(google.cameras.last.bearing, 30);
      expect(google.cameras.last.tilt, 20);
    });

    testWidgets('fits places inside the padding without asking Google', (
      WidgetTester tester,
    ) async {
      final MagicMapController controller = MagicMapController();
      const EdgeInsets padding = EdgeInsets.only(bottom: 300);
      await tester.pumpWidget(
        mapApp(
          MagicMap(position: _centre, controller: controller, padding: padding),
        ),
      );
      await tester.pump();
      controller.fit(const <MapPosition>[_centre, _north]);

      final CameraPosition camera = google.cameras.last;
      final MapProjection projection = MapProjection(
        camera: MapCamera(
          MapPosition(camera.target.latitude, camera.target.longitude),
          zoom: camera.zoom,
        ),
        size: const Size(390, 600),
        padding: padding,
      );
      for (final MapPosition place in <MapPosition>[_centre, _north]) {
        expect(
          const Rect.fromLTRB(
            31,
            31,
            359,
            269.1,
          ).contains(projection.toScreen(place)),
          isTrue,
        );
      }
    });

    testWidgets('holds its place when the padding changes, after Google', (
      WidgetTester tester,
    ) async {
      Widget app(double bottom) => mapApp(
        MagicMap(
          position: _centre,
          padding: EdgeInsets.only(bottom: bottom),
        ),
      );
      await tester.pumpWidget(app(0));
      await tester.pump();
      expect(google.log, isEmpty);

      await tester.pumpWidget(app(200));
      await tester.pump();

      expect(google.log, <String>['padding', 'move']);
      expect(google.cameras.single.target, const LatLng(41, 29));
    });

    testWidgets('goes on to its goal when the padding changes on the way', (
      WidgetTester tester,
    ) async {
      final MagicMapController controller = MagicMapController();
      Widget app(double bottom) => mapApp(
        MagicMap(
          position: _centre,
          controller: controller,
          padding: EdgeInsets.only(bottom: bottom),
        ),
      );
      await tester.pumpWidget(app(0));
      await tester.pump();
      controller.moveTo(_north);
      await tester.pumpWidget(app(200));
      await tester.pump();

      expect(google.log, <String>['animate', 'padding', 'animate']);
      expect(google.cameras.last.target, const LatLng(41.01, 29));
    });

    testWidgets('starts in the middle of what the padding leaves', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        mapApp(
          const MagicMap(
            position: _centre,
            padding: EdgeInsets.only(bottom: 200),
          ),
        ),
      );
      await tester.pump();

      expect(google.log, <String>['move']);
      expect(google.cameras.single.target, const LatLng(41, 29));
    });
  });

  testWidgets('a screen reader reaches the marks where the camera rests', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final List<String> taps = <String>[];
    await tester.pumpWidget(
      mapApp(
        MagicMap(
          position: _centre,
          marks: const <MapMark>[
            MapMark(id: 'a', position: _centre, label: 'First'),
          ],
          onMarkTap: taps.add,
        ),
      ),
    );
    await tester.pump();
    Rect box() => tester.getRect(
      find.byKey(const ValueKey<String>('magic_google_maps.semantics.a')),
    );
    expect(box().bottomCenter.dy, closeTo(300, 0.01));

    tester.semantics.performAction(
      find.semantics.byLabel('First'),
      SemanticsAction.tap,
    );
    expect(taps, <String>['a']);

    // A finger goes through to the map.
    await tester.tapAt(box().center);
    expect(google.touches, 1);
    expect(taps, <String>['a']);

    google.drag(const CameraPosition(target: LatLng(50, 29), zoom: 14));
    await tester.pump();
    expect(box().bottom, closeTo(600, 0.01));
    handle.dispose();
  });
}
