import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic_google_maps/magic_google_maps.dart';

const Size _size = Size(390, 600);
const MapPosition _centre = MapPosition(41, 29);

Matcher _near(MapPosition position, [double within = 1e-6]) =>
    isA<MapPosition>()
        .having(
          (p) => p.latitude,
          'latitude',
          closeTo(position.latitude, within),
        )
        .having(
          (p) => p.longitude,
          'longitude',
          closeTo(position.longitude, within),
        );

Matcher _at(Offset offset, [double within = 1e-6]) => isA<Offset>()
    .having((o) => o.dx, 'dx', closeTo(offset.dx, within))
    .having((o) => o.dy, 'dy', closeTo(offset.dy, within));

MapProjection _projection(
  MapPosition position, {
  double zoom = 12,
  double bearing = 0,
  EdgeInsets padding = EdgeInsets.zero,
}) => MapProjection(
  camera: MapCamera(position, zoom: zoom, bearing: bearing),
  size: _size,
  padding: padding,
);

void main() {
  group('Web Mercator', () {
    test('the world is 256 logical pixels wide at zoom 0 and doubles', () {
      const MapPosition origin = MapPosition(0, 0);

      for (final (double zoom, double quarter) in <(double, double)>[
        (0, 64),
        (1, 128),
        (3, 512),
      ]) {
        final MapProjection projection = _projection(origin, zoom: zoom);

        expect(
          projection.toScreen(const MapPosition(0, 90)),
          _at(Offset(195 + quarter, 300)),
        );
      }
    });

    test('puts a known latitude where Mercator puts it', () {
      // ln(tan(pi/4 + 60deg/2)) = 1.3169579 of pi, half the world is 128.
      expect(
        _projection(
          const MapPosition(0, 0),
          zoom: 0,
        ).toScreen(const MapPosition(60, 0)).dy,
        closeTo(300 - 128 * 1.3169578969248166 / 3.141592653589793, 1e-9),
      );
    });

    test('a point goes to the screen and back', () {
      for (final double bearing in <double>[0, 35, 270]) {
        final MapProjection projection = _projection(
          _centre,
          bearing: bearing,
          padding: const EdgeInsets.only(bottom: 200),
        );
        const MapPosition place = MapPosition(41.02, 28.97);

        expect(projection.toPosition(projection.toScreen(place)), _near(place));
      }
    });

    test('the camera stands in the middle of what the padding leaves', () {
      final MapProjection projection = _projection(
        _centre,
        padding: const EdgeInsets.only(top: 40, bottom: 240, left: 10),
      );

      expect(projection.toScreen(_centre), _at(const Offset(200, 200)));
    });

    test('north turns to the left when the camera looks east', () {
      final Offset north = _projection(
        _centre,
        bearing: 90,
      ).toScreen(const MapPosition(41.01, 29));

      expect(north.dx, lessThan(195));
      expect(north.dy, closeTo(300, 1e-6));
    });

    test('a place across the date line is near, not a world away', () {
      final Offset place = _projection(const MapPosition(0, 179.9))
          .toScreen(const MapPosition(0, -179.9));

      expect(place.dx, greaterThan(195));
      expect(place.dx, lessThan(195 + 600));
    });

    test('holds a place under the finger while the zoom changes', () {
      final MapProjection projection = _projection(
        _centre,
        padding: const EdgeInsets.only(bottom: 100),
      );
      const Offset finger = Offset(40, 80);
      final MapPosition under = projection.toPosition(finger);

      final MapCamera camera = projection.cameraHolding(
        under,
        finger,
        zoom: 14,
      );

      expect(camera.zoom, 14);
      expect(
        MapProjection(
          camera: camera,
          size: _size,
          padding: projection.padding,
        ).toPosition(finger),
        _near(under),
      );
    });

    test('a drag past the pole stops at the edge of the world', () {
      final MapProjection projection = _projection(
        const MapPosition(80, 0),
        zoom: 3,
      );
      final MapCamera camera = projection.cameraHolding(
        const MapPosition(80, 0),
        const Offset(195, 5000),
      );

      expect(camera.position.latitude, closeTo(85.0511, 1e-3));
    });
  });

  group('the view', () {
    test('names the corners of what the padding leaves', () {
      final MapProjection projection = _projection(
        _centre,
        padding: const EdgeInsets.only(bottom: 200),
      );
      final MapView view = projection.view;

      expect(view.position, _centre);
      expect(view.zoom, 12);
      expect(
        view.bounds.southWest,
        _near(projection.toPosition(const Offset(0, 400))),
      );
      expect(
        view.bounds.northEast,
        _near(projection.toPosition(const Offset(390, 0))),
      );
      expect(view.bounds.contains(_centre), isTrue);
      expect(view.bounds.contains(const MapPosition(42, 29)), isFalse);
    });

    test('bounds over the date line contain both sides', () {
      final MapBounds bounds = _projection(const MapPosition(0, 179.99))
          .view
          .bounds;

      expect(bounds.southWest.longitude, greaterThan(0));
      expect(bounds.northEast.longitude, lessThan(0));
      expect(bounds.contains(const MapPosition(0, 179.999)), isTrue);
      expect(bounds.contains(const MapPosition(0, -179.999)), isTrue);
      expect(bounds.contains(const MapPosition(0, 0)), isFalse);
    });

    test('a view wider than the world is the whole world', () {
      final MapBounds bounds = _projection(
        const MapPosition(0, 50),
        zoom: 0,
      ).view.bounds;

      expect(bounds.southWest.longitude, -180);
      expect(bounds.northEast.longitude, 180);
    });

    test('a turned camera widens the bounds around the turned view', () {
      final MapBounds straight = _projection(_centre).view.bounds;
      final MapBounds turned = _projection(_centre, bearing: 45).view.bounds;

      expect(
        turned.northEast.longitude,
        greaterThan(straight.northEast.longitude),
      );
    });
  });

  group('fitting', () {
    const List<MapPosition> places = <MapPosition>[
      MapPosition(41.00, 28.90),
      MapPosition(41.08, 29.05),
      MapPosition(40.97, 29.10),
    ];

    void expectAllInside(
      List<MapPosition> positions,
      MapCamera camera,
      EdgeInsets padding,
    ) {
      final MapProjection projection = MapProjection(
        camera: camera,
        size: _size,
        padding: padding,
      );
      final Rect free = padding.deflateRect(Offset.zero & _size).inflate(1e-3);
      for (final MapPosition position in positions) {
        expect(free.contains(projection.toScreen(position)), isTrue);
      }
    }

    test('every position lies inside the padding, touching two sides', () {
      const EdgeInsets padding = EdgeInsets.fromLTRB(20, 60, 20, 320);
      final MapCamera camera = MapCamera.fitting(
        places,
        size: _size,
        padding: padding,
      );

      expectAllInside(places, camera, padding);

      final MapProjection projection = MapProjection(
        camera: camera,
        size: _size,
        padding: padding,
      );
      final Iterable<Offset> spots = places.map(projection.toScreen);
      final Iterable<double> xs = spots.map((Offset spot) => spot.dx);
      final Iterable<double> ys = spots.map((Offset spot) => spot.dy);
      double span(Iterable<double> values) =>
          values.reduce((a, b) => a > b ? a : b) -
          values.reduce((a, b) => a < b ? a : b);
      expect(
        (span(xs) - 350).abs() < 1e-3 || (span(ys) - 220).abs() < 1e-3,
        isTrue,
      );
    });

    test('works for a turned camera', () {
      final MapCamera camera = MapCamera.fitting(
        places,
        size: _size,
        bearing: 60,
      );

      expect(camera.bearing, 60);
      expectAllInside(places, camera, EdgeInsets.zero);
    });

    test('one position, or the same twice, stops at the largest zoom', () {
      for (final List<MapPosition> positions in <List<MapPosition>>[
        <MapPosition>[_centre],
        <MapPosition>[_centre, _centre],
      ]) {
        final MapCamera camera = MapCamera.fitting(
          positions,
          size: _size,
          maxZoom: 15,
        );

        expect(camera.zoom, 15);
        expect(camera.position, _near(_centre));
      }
    });

    test('takes the short way over the date line', () {
      const List<MapPosition> positions = <MapPosition>[
        MapPosition(-17, 179),
        MapPosition(-18, -179),
      ];
      final MapCamera camera = MapCamera.fitting(positions, size: _size);

      expect(camera.position.longitude.abs(), closeTo(180, 1e-6));
      expect(camera.zoom, greaterThan(6));
    });

    test('a padding that leaves nothing still answers a camera', () {
      final MapCamera camera = MapCamera.fitting(
        places,
        size: _size,
        padding: const EdgeInsets.all(400),
      );

      expect(
        camera.zoom,
        inInclusiveRange(MapCamera.minZoom, MapCamera.maxZoom),
      );
      expect(camera.position.latitude.isFinite, isTrue);
    });

    test('no position is a mistake of the caller', () {
      expect(
        () => MapCamera.fitting(const <MapPosition>[], size: _size),
        throwsArgumentError,
      );
    });
  });
}
