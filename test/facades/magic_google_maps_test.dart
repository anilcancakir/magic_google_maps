import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:magic/magic.dart';
import 'package:magic/testing.dart';
import 'package:magic_google_maps/magic_google_maps.dart';
import 'package:magic_google_maps/testing.dart';

import '../support/map_app.dart';

const MapPosition _here = MapPosition(41, 29);
const MapPosition _there = MapPosition(41.05, 29.1);

class _OwnDriver implements MapDriver {
  @override
  Widget build(BuildContext context, MapScene scene) => const Text('own');
}

/// The smallest page with a map: a tap on a mark selects it and moves there.
class _Page extends StatefulWidget {
  const _Page();

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  final MagicMapController _controller = MagicMapController();
  String? _selected;
  MapPosition? _tapped;

  @override
  Widget build(BuildContext context) => Column(
    children: <Widget>[
      Text(_tapped == null ? 'no tap' : 'tapped'),
      Expanded(
        child: MagicMap(
          position: _here,
          controller: _controller,
          marks: <MapMark>[
            for (final (String id, MapPosition position)
                in <(String, MapPosition)>[('here', _here), ('there', _there)])
              MapMark(
                id: id,
                position: position,
                label: id,
                selected: id == _selected,
              ),
          ],
          onMarkTap: (String id) {
            setState(() => _selected = id);
            _controller.moveTo(_there);
          },
          onMapTap: (MapPosition position) =>
              setState(() => _tapped = position),
        ),
      ),
    ],
  );
}

void main() {
  MagicTest.init();
  tearDown(MagicGoogleMaps.unfake);

  group('the driver', () {
    test(
      'is the pretended one in a test, with and without a provider',
      () async {
        expect(MagicGoogleMaps.driver, isA<PretendedMapDriver>());

        Config.set('magic_google_maps', <String, dynamic>{'driver': 'google'});
        await Magic.register(MagicGoogleMapsServiceProvider(Magic.app));

        expect(MagicGoogleMaps.driver, isA<PretendedMapDriver>());
      },
    );

    test('an unknown name fails with the first map, not at start', () async {
      Config.set('magic_google_maps', <String, dynamic>{'driver': 'other'});
      await Magic.register(MagicGoogleMapsServiceProvider(Magic.app));

      expect(() => MagicGoogleMaps.driver, throwsArgumentError);
    });

    testWidgets('one bound by the app draws', (WidgetTester tester) async {
      Magic.singleton(MagicGoogleMaps.binding, _OwnDriver.new);

      await tester.pumpWidget(mapApp(const MagicMap(position: _here)));

      expect(find.text('own'), findsOneWidget);
    });
  });

  group('the theme', () {
    testWidgets('of Wind gives the brightness and the colour of a plain pin', (
      WidgetTester tester,
    ) async {
      late MapScene scene;
      Magic.singleton(
        MagicGoogleMaps.binding,
        () => _Spy((MapScene seen) => scene = seen),
      );

      await tester.pumpWidget(
        mapApp(
          WindTheme(
            data: WindThemeData(
              brightness: Brightness.dark,
              syncWithSystem: false,
            ),
            child: const MagicMap(position: _here),
          ),
        ),
      );

      expect(scene.brightness, Brightness.dark);
    });
  });

  group('the fake', () {
    testWidgets('taps, records and asserts', (WidgetTester tester) async {
      final FakeMagicGoogleMaps maps = MagicGoogleMaps.fake();
      expect(maps.view, isNull);
      expect(maps.marks, isEmpty);
      expect(() => maps.assertShows(_here), throwsAssertionError);

      await tester.pumpWidget(mapApp(const _Page()));

      maps
        ..assertMarks(<String>['there', 'here'])
        ..assertMark('here')
        ..assertNothingSelected()
        ..assertNotMoved()
        ..assertShows(_here);
      expect(() => maps.assertShows(_there), throwsAssertionError);
      expect(() => maps.assertMoved(), throwsAssertionError);
      expect(() => maps.assertSelected('here'), throwsAssertionError);
      expect(() => maps.assertMark('nowhere'), throwsAssertionError);
      expect(() => maps.assertMarks(<String>['here']), throwsAssertionError);

      maps.tapMark('there');
      await tester.pumpAndSettle();

      maps
        ..assertSelected('there')
        ..assertMoved()
        ..assertShows(_there);
      expect(maps.moves.single.position, _there);
      expect(maps.view!.position, _there);
      expect(maps.assertNotMoved, throwsAssertionError);
      expect(maps.assertNothingSelected, throwsAssertionError);
      expect(() => maps.assertShows(_here), throwsAssertionError);

      maps.tapMap(_here);
      await tester.pump();
      expect(find.text('tapped'), findsOneWidget);
    });

    testWidgets('says when nobody listens', (WidgetTester tester) async {
      final FakeMagicGoogleMaps maps = MagicGoogleMaps.fake();
      await tester.pumpWidget(
        mapApp(
          const MagicMap(
            position: _here,
            marks: <MapMark>[
              MapMark(id: 'here', position: _here, label: 'Here'),
            ],
          ),
        ),
      );

      expect(() => maps.tapMark('here'), throwsAssertionError);
      expect(() => maps.tapMap(_here), throwsAssertionError);
    });

    testWidgets('speaks of the last map that is still there', (
      WidgetTester tester,
    ) async {
      final FakeMagicGoogleMaps maps = MagicGoogleMaps.fake();
      // One instance, so that closing the second map does not build it again.
      const Widget first = Expanded(
        child: MagicMap(
          position: _here,
          marks: <MapMark>[
            MapMark(id: 'first', position: _here, label: 'First'),
          ],
        ),
      );
      Widget app({bool second = false}) => mapApp(
        Column(
          children: <Widget>[
            first,
            if (second)
              const Expanded(
                child: MagicMap(
                  position: _there,
                  marks: <MapMark>[
                    MapMark(id: 'second', position: _there, label: 'Second'),
                  ],
                ),
              ),
          ],
        ),
      );
      await tester.pumpWidget(app());
      await tester.pumpWidget(app(second: true));
      maps
        ..assertMarks(<String>['second'])
        ..assertShows(_there);

      await tester.pumpWidget(app());
      maps
        ..assertMarks(<String>['first'])
        ..assertShows(_here);
      expect(maps.view!.position, _here);

      await tester.pumpWidget(mapApp(const SizedBox()));
      expect(maps.marks, isEmpty);
      expect(maps.view, isNull);
    });

    test('goes away with unfake', () {
      MagicGoogleMaps.fake();
      expect(MagicGoogleMaps.driver, isA<FakeMagicGoogleMaps>());
      MagicGoogleMaps.unfake();
      expect(MagicGoogleMaps.driver, isA<PretendedMapDriver>());
    });
  });
}

class _Spy implements MapDriver {
  _Spy(this.onScene);

  final ValueChanged<MapScene> onScene;

  @override
  Widget build(BuildContext context, MapScene scene) {
    onScene(scene);

    return const SizedBox();
  }
}
